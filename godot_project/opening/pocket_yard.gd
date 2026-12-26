extends "res://silver_stitch/fable/yard.gd"

const Corner=preload("res://opening/yard_corner.gd")

# The memory camera faces the laundry line. Its centre is the same survey
# point as the evening yard, translated to the sheet shader's coordinates.
func scenery()->void:
	var offset=Vector3(0.,0.,-1.)-Corner.RACK
	var home=preload("res://opening/granny_house.gd").new()
	add_child(home)
	home.build()
	home.position+=offset
	home.set_power(.74)
	var chair=preload("res://opening/porch_props.gd").new()
	add_child(chair)
	chair.build()
	chair.position=Corner.CHAIR+offset
	chair.scale=Vector3.ONE*1.16
	var sun=DirectionalLight3D.new()
	add_child(sun)
	sun.basis=Basis.looking_at(Vector3(.52,-.72,-.48).normalized(),Vector3.UP)
	sun.light_color=Color("ffe1b2")
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=30.
	art("valley",Vector3(0,-15,-42),78.,35.,Vector4(0,0,1,1),0.,Vector3.ONE,0.)
	for i in range(-2,3):
		art("apple",Vector3(i*5.5,-1.9,-10.-abs(i)),11.,6.+cos(i*3.),Vector4(0,0,1,1),.04,Vector3(.9,.97,1.08))
		art("kit",Vector3(i*5.44,-.7,-4.2),5.55,1.68,Vector4(.0,.315,1.,.288),.06)
		art("kit",Vector3(i*3.12,-.16,-1.86),3.42,1.49,Vector4(.231,.615,.478,.374))
	art("apple",Vector3(6.17,.5,-2.65),11.86,6.79,Vector4(0,0,1,1),.061)
	art("kit",Vector3(6.85,.0,-1.12),2.45,2.39,Vector4(.719,.613,.28,.383))
	shadow(Vector3(-2.64,.0,.27),1.32,.66)

func build(tex:Texture2D)->void:
	for key in ["valley","apple","kit","linen"]:
		maps[key]=load("res://assets/courtyard/%s.png"%key)
	scenery()
	terrace(-8.,8.,0.)
	laundry(tex)
	foot=shadow(Vector3.ZERO,1.32,.62)
