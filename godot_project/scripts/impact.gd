extends RefCounted

enum Force { LIGHT=1, HEAVY=2, EXTREME=3 }
enum Armor { NONE, LIGHT, HEAVY, UNBREAKABLE }

static func force_for(move:String) -> Force:
	match move:
		"charged_finisher", "enhanced_counter":return Force.HEAVY
		"energy_release":return Force.EXTREME
	return Force.LIGHT

static func breaks(force:Force, armor:Armor) -> bool:
	return int(force)>int(armor)
