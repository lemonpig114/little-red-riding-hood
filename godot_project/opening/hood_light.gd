extends CanvasLayer

# Bind only the live hero. Indoor and valley actors can be replaced mid-session.
const MAPS = preload("res://opening/hood_relief.res")
var enabled := true
var actor
var inks := []
var last_key := Vector4.ZERO
var last_ground := Vector4.ZERO
var last_wick := Vector4.ZERO
var last_warmth := -1.
var last_grove := 0.
var last_loss := 0.
var badge := Label.new()
var life := 0.

func _ready():
	layer = 85
	add_child(badge)
	badge.position = Vector2(48,42)
	badge.add_theme_font_size_override("font_size",27)
	badge.add_theme_color_override("font_color",Color("ffeaca"))
	badge.add_theme_constant_override("outline_size",7)
	badge.hide()

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_L:
		enabled = not enabled
		badge.text = "L　角色光影  ·  " + ("立体" if enabled else "原版")
		life = 1.45
		badge.show()
		get_viewport().set_input_as_handled()
		refresh(get_parent())

func _process(dt):
	if life>0.:
		life=maxf(0.,life-dt)
		badge.modulate.a=smoothstep(0.,.33,life)
		if life==0.:badge.hide()
	refresh(get_parent())

func bind_actor(h,wood):
	for ink in inks:ink.set_shader_parameter("relief_key",Vector4.ZERO)
	inks.clear()
	actor=h
	var fields=MAPS.get_meta("fields")
	for part in h.rig_root.find_children("*","CanvasItem",true,false):
		if not part is Sprite2D and not part is Polygon2D:continue
		if not part.material is ShaderMaterial or not part.texture:continue
		var tag=part.texture.resource_path.get_file().get_basename()
		if not fields.has(tag):continue
		var ink=part.material
		ink.set_shader_parameter("relief_map",fields[tag])
		ink.set_shader_parameter("relief_leaves",wood)
		inks.append(ink)

func refresh(s):
	var bed=s.bedroom
	var grove=s.spur.valley
	var h=bed.girl if bed.active else (grove.hero if grove else s.hero)
	if not is_instance_valid(h):return
	var sun=s.daylight
	var changed=not is_instance_valid(actor) or actor!=h
	if changed:bind_actor(h,sun.wood.get_texture())
	var key=Vector4.ZERO
	var ground=Vector4.ZERO
	var wick=Vector4.ZERO
	var warmth=0.
	var grove_light=0.
	var loss:float=grove.daylight_loss if grove else 0.
	if enabled and bed.active:
		var c=bed.candle
		var tip=c.to_global(c.WICK)
		var flicker=.92+.045*sin(bed.clock*6.9)+.035*sin(bed.clock*10.61)
		wick=Vector4(tip.x,tip.y,bed.bed.heat*flicker,bed.stage.scale.x)
		key=Vector4(-.81,-.53,.23,1.)
	elif enabled and sun.enabled:
		var d=sun.solar.view_to_sun
		var power=sun.strength*sun.solar.sunlight
		warmth=clampf((sun.direct.r-sun.direct.b)*1.75,0.,1.)
		if grove and grove.portal and grove.portal.vista.modulate.a>0.:
			grove_light=grove.portal.vista.modulate.a*grove.portal.modulate.a
			var sky=grove.portal.vista.grove.canvas_sun()
			key=Vector4(d.x,-d.y,d.z,power).lerp(Vector4(sky.x,sky.y,sky.z,.91),grove_light)
			warmth=lerpf(warmth,.58,grove_light)
			if loss>0.:
				key.w=(.91+.12*smoothstep(0.,.50,loss))*(1.-.75*smoothstep(.5,.75,loss))
				warmth=lerpf(.58,.96,smoothstep(.25,.5,loss))*(1.-smoothstep(.5,.75,loss))
			if absf(h.position.x-grove.portal.lamp.position.x)<560.:
				var tip=grove.portal.lamp.transform*Vector2(0.,108.)
				wick=Vector4(tip.x,tip.y,grove.portal.lamp_power,1.)
		elif grove and grove.room>1:
			# Deeper rooms have a painted sky, no road canopy or solar clock.
			key=Vector4(-.72,-.65,.24,.68)
			warmth=.24
		else:
			key=Vector4(d.x,-d.y,d.z,power)
			if sun.active:
				var slice=sun.bounce.material.get_shader_parameter("slice")
				ground=Vector4(slice.x,h.position.y+maxf(0.,s.floor_at(h.position.x)-h.position.y),sun.cast.x,sun.cast.y)
	for ink in inks:
		if changed or loss!=last_loss:ink.set_shader_parameter("day_loss",loss)
		if changed or grove_light!=last_grove:
			ink.set_shader_parameter("grove_light",grove_light)
			if grove_light>0. and (changed or last_grove==0.):
				ink.set_shader_parameter("canopy",grove.portal.vista.grove.canopy)
		if changed or key!=last_key:ink.set_shader_parameter("relief_key",key)
		if changed or ground!=last_ground:ink.set_shader_parameter("relief_ground",ground)
		if changed or wick!=last_wick:ink.set_shader_parameter("relief_wick",wick)
		if changed or warmth!=last_warmth:ink.set_shader_parameter("relief_warmth",warmth)
	last_key=key
	last_loss=loss
	last_grove=grove_light
	last_ground=ground
	last_wick=wick
	last_warmth=warmth
