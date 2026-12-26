extends Node2D
# A second, projected FK layer for the V6 plates. One indexed surface so that
# the coat keeps its original UVs, pigment, eye tracking and z order.
const TRACK=preload("breath_track.gd")
const PAUSE=preload("pause_pose.gd")
var pause=PAUSE.new()
var actor
var cast_mesh
const SIZE=Vector2(756,494)
var base=PackedVector2Array()
var uv=PackedVector2Array()
var triangles=PackedInt32Array()
var fields={}
var elapsed=0.
var clock=0.
var weight=0.
var stroke=0.
var plate=""
var draw_clip=""

func _ready():
	use_parent_material=true
	hide()
	var cols=[0]+pause.TRACK.X+[756]
	var rows=[0,44,62,80,98,116,134,152]+pause.TRACK.Y+[494]
	for y in rows:
		for x in cols:
			var at=Vector2(x,y)
			var i=base.size()
			base.append(at-SIZE*.5)
			uv.append(at/SIZE)
			if x and y:
				var j=i-cols.size()
				triangles.append_array(PackedInt32Array([j-1,j,i,j-1,i,i-1]))
	pause.build(base,rows.find(pause.TRACK.Y[0]))
	for key in TRACK.PLATES:
		var travel=PackedVector2Array()
		var data=Marshalls.base64_to_raw(TRACK.PLATES[key])
		for i in base.size():
			var pt=base[i]+SIZE*.5
			var x=(pt.x-TRACK.X[0])/18.
			var y=(pt.y-TRACK.Y[0])/18.
			if x<=0. or x>=20. or y<0. or y>=17.:
				travel.append(Vector2.ZERO)
				continue
			var row=floori(y)
			var col=floori(x)
			var a=(row*TRACK.X.size()+col)*2
			var b=a+TRACK.X.size()*2
			travel.append(_pair(data,a).lerp(_pair(data,a+2),x-col).lerp(
				_pair(data,b).lerp(_pair(data,b+2),x-col),y-row))
		fields[key]=travel

func _pair(data,i):
	return Vector2(data.decode_s8(i),data.decode_s8(i+1))/16.

func follow(dx,dt):
	var sprite=get_parent()
	var clip=sprite.texture.resource_path.get_file().get_basename()
	draw_clip=pause.follow(sprite,clip,dx,dt)
	if actor:actor.portrait(sprite,draw_clip,pause.eyelid)
	clock+=dt
	# The look-back already has a separately authored breathing loop.
	var authored=clip.begins_with("rest") or (clip.begins_with("wait") and clip!="wait00") or clip.begins_with("bound")
	elapsed=elapsed+dt if absf(dx)<.001 and not authored else 0.
	weight=move_toward(weight,1. if elapsed>.06 else 0.,dt*(2.8 if elapsed>.06 else 5.5))
	if weight==0.:stroke=0.
	var active_pose=actor and actor.has_mesh()
	if not active_pose and weight==0. and pause.swing==0. and pause.settle==0. and pause.landed_plate==null:
		if visible:
			stroke=0.
			hide()
			sprite.self_modulate.a=1.
		return
	# Continue the same breath through a word boundary, changes of pose and
	# the scent holds. A slightly quicker intake, three unequal breaths.
	var a=clock*TAU/3.55
	stroke=sin(a+.19*sin(a)+.12*sin(a/3.))*weight*(.91+.09*cos(a/3.))
	plate=draw_clip if fields.has(draw_clip) else "idle00"
	if clip.begins_with("listen") or clip.begins_with("wolfsmell"):
		var frame:int=actor.sniff_index(clip) if actor else int(clip.right(2))
		if frame>=18 and frame<=35:plate="listen24"
		elif frame>35 and frame<=40:plate="listen37"
	sprite.self_modulate.a=0.
	show()
	queue_redraw()

func _draw():
	if not visible:return
	var vertices=base.duplicate()
	var travel=fields[plate]
	if stroke!=0.:
		for i in vertices.size():
			vertices[i]+=travel[i]*stroke
	pause.offsets(draw_clip,base,vertices,actor.tail_gain if actor else 1.)
	if actor:actor.apply(vertices,draw_clip)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,vertices,
		PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),pause.last_texture.get_rid())

	if cast_mesh and cast_mesh.is_visible_in_tree():
		var canvas=cast_mesh.get_canvas_item()
		RenderingServer.canvas_item_clear(canvas)
		RenderingServer.canvas_item_add_triangle_array(canvas,triangles,vertices,
			PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),pause.last_texture.get_rid())
