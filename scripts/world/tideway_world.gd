extends "res://scripts/world/island_world.gd"
class_name TidewayKeysWorld

func _landmarks()->void:
	var gantries:Array[Transform3D]=[]
	var beams:Array[Transform3D]=[]
	var markings:Array[Transform3D]=[]
	var lights:Array[Transform3D]=[]
	for x in [-553,625]:
		for z in [-400,400]:
			for t in [-38,38]:
				for s in [-1,1]:
					gantries.append(Transform3D(Basis.from_scale(Vector3(2,27,1.7)),Vector3(x+t,13,z+s*8)))
					lights.append(Transform3D(Basis.from_scale(Vector3(2.1,0.6,1.8)),Vector3(x+t,26.8,z+s*8)))
				beams.append(Transform3D(Basis.from_scale(Vector3(2,2,18)),Vector3(x+t,23,z)))
	for z in range(-665,716,22):
		for side in [-1,1]:
			lights.append(Transform3D(Basis.from_scale(Vector3(0.4,0.18,1.2)),Vector3(1190+side*14.7,0.1,z)))
	for z in [500,-500]:
		for x in range(1177,1204,3):
			markings.append(Transform3D(Basis.from_scale(Vector3(1.5,0.016,6)),Vector3(x,0.032,z)))
	for side in [-1,1]:
		markings.append(Transform3D(Basis.from_scale(Vector3(0.28,0.014,1398)),Vector3(1190+side*14.1,0.025,15)))
	_instances(self,gantries,_unit_box_mesh(),_make_material(Color("dc5b31"),0.7))
	_instances(self,beams,_unit_box_mesh(),_make_material(Color("ed9638"),0.7))
	_instances(self,markings,_unit_box_mesh(),_make_material(Color("ffefd2"),0.88))
	_instances(self,lights,_unit_box_mesh(),_lamps)

func _bridge(a: Vector3, b: Vector3, w: float, marks: Batch) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP)
	# Keep railings inside the two channels, clear of coast road junctions.
	var x0 := -600 if a.x<0 else 544
	var x1 := -490 if a.x<0 else 680
	a.x=x0
	b.x=x1
	var dist := b.x - a.x
	for s in [-1,1]:
		var v:Vector3=side*s*(w*0.5-0.05)
		var up:=Vector3.UP
		var rail := StaticBody3D.new()
		rail.name = "ChannelRail"
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(dist, 1.0, 0.18)
		collider.shape = box
		rail.position = (a + b) * 0.5 + v + up * 0.5
		rail.add_child(collider)
		add_child(rail)
		marks.quad(a+v,b+v,b+v+up*0.38,a+v+up*0.38,side,Color("c7bfae"))
		marks.quad(a+v+up*0.92,b+v+up*0.92,b+v+up,a+v+up,side,Color("e5e3cd"))
		for l in range(0,int(dist),3):
			var p:=a+v+dir*l
			marks.quad(p,p+dir*0.12,p+dir*0.12+up,p+up,side,Color("4d6b68"))

func district_at(p:Vector3)->String:
	var point:=Vector2(p.x,p.z)
	var near:=INF
	var title:="TIDEWAY KEYS"
	for area in _data.places:
		var q:Array=_data.places[area]
		var d:=point.distance_to(Vector2(q[0],q[1]))
		if d<near:
			near=d
			title=area.to_upper()
	return title
