extends Node2D
const Cue=preload("res://silver_stitch/fable/guide.gd")
var words=Label.new()
var name_tag=Label.new()
var extra=Label.new()
var title=Label.new()
var enabled:=true

func _ready()->void:
	var serif=SystemFont.new()
	serif.font_names=["STZhongsong","SimSun","Noto Serif CJK SC","Microsoft YaHei"]
	var font=SystemFont.new()
	font.font_names=["Microsoft YaHei","Noto Sans CJK SC","SimHei"]
	for l in [words,name_tag,extra,title]:
		add_child(l)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		l.size=Vector2(1920,78)
		l.mouse_filter=Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font",serif if l==title else font)
		l.add_theme_color_override("font_color",Color("ffdeb0" if l==name_tag else "fff5e2"))
		l.add_theme_constant_override("outline_size",6 if l==words else 4)
		l.add_theme_color_override("font_outline_color",Color(.08,.04,.07,.78))
		l.add_theme_color_override("font_shadow_color",Color(.08,.04,.07,.95))
		l.add_theme_constant_override("shadow_offset_y",3)
	words.add_theme_font_size_override("font_size",38)
	name_tag.add_theme_font_size_override("font_size",26)
	extra.add_theme_font_size_override("font_size",29)
	title.add_theme_font_size_override("font_size",73)
	words.position.y=935
	extra.position.y=952
	name_tag.position.y=882
	title.position.y=205
	title.text="半  个  钟  头"

func clear()->void:
	visible=enabled
	for l in [title,words,name_tag,extra]:l.visible=false

func speak(who:String,line:String,t:float,a:float,b:float)->void:
	if t<a or t>=b:return
	var strength=Cue.gate(t,a,a+.34,b-.4,b)
	words.text=line
	words.visible=true
	words.modulate.a=strength
	name_tag.visible=not who.is_empty()
	name_tag.text=who
	name_tag.modulate.a=strength

func hint(line:String,t:float,a:=0.,b:=1.0e9)->void:
	if t<a or t>=b:return
	extra.visible=true
	extra.text=line
	extra.modulate.a=Cue.gate(t,a,a+.4,b-.4,b)

func dialogue(t:float)->void:
	for entry in Cue.LINES:
		speak(entry[2],entry[3],t,entry[0],entry[1])

func epilogue(t:float)->void:
	speak("","小红帽从来没有走过这条路。",t,.38,4.35)
	speak("","她也从来不知道，篱笆的另一边，已经这么晚了。",t,4.62,9.53)
	title.visible=t>=8.86 and t<14.62
	title.modulate.a=Cue.gate(t,8.86,10.83,13.31,14.62)
	hint("R   重看　　　 H   隐藏文字　　　 Esc   退出",t,15.,21.)
