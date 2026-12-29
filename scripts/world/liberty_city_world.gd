extends "res://scripts/world/island_world.gd"
class_name LibertyCityWorld

func district_at(p:Vector3)->String:
	for zone in _data.places:
		if p.x>=zone[1] and p.x<=zone[3] and p.z>=zone[2] and p.z<=zone[4]:
			return str(zone[0]).to_upper()
	return "LIBERTY CITY"
