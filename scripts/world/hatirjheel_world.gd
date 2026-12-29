extends MapWorld
class_name HatirjheelWorldGenerator

# Local tangent plane in metres. +X east, -Z north.
# Map data © OpenStreetMap contributors, ODbL 1.0. See MAP_LICENSE.md.
const START := Vector3(-511.615,0.82,-270.745)
const ANGLE := -0.7066
const CELL := 200.0
const LIMIT := Rect2(-2880,-2140,5200,3400)
const MAP_ATLAS := preload("res://assets/maps/hatirjheel/atlas.png")
const MAP_SHORE := preload("res://assets/maps/hatirjheel/lake.png")
var active_tree_collision_count:=0
var generated_building_count := 0
var bridge_feature_count := 0
var maximum_bridge_deck_height := 0.0
var _environment:Environment
var _sun:DirectionalLight3D
var _rain:GPUParticles3D
var _asphalt_material:ShaderMaterial
var _sidewalk_material:StandardMaterial3D
var _lamps:StandardMaterial3D
var _facade:=BuildingFactory.city_material()
var _districts:Dictionary
var _buckets:Dictionary={}
var _loaded:Dictionary={}
var _last:=Vector2i(999,999)
var _shore:Image
var _cooldown:=0.0
var _debug:=false
var _water:ShaderMaterial
var _park:=StandardMaterial3D.new()
var _paint:=StandardMaterial3D.new()
var _details:=StandardMaterial3D.new()
var _water_taxi:Node3D
var _water_taxi_clock:=0.0
var _ways:Dictionary={}
var _objects:Dictionary={}
var _bridge_features:Array[Dictionary]=[]
var _traffic_routes:Array[Dictionary]=[]
var _traffic_actors:Array[Dictionary]=[]

class Batch:
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	func tri(a:Vector3,b:Vector3,c:Vector3,n:Vector3,col:Color)->void:
		for p:Vector3 in [a,b,c]:
			points.append(p)
			normals.append(n)
			colors.append(col)
	func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,col:Color)->void:
		tri(a,b,c,n,col)
		tri(a,c,d,n,col)
	func ribbon(a:Vector3,b:Vector3,width:float,col:Color,extend:=0.0)->void:
		var u:Vector3=(b-a).normalized()
		var v:=u.cross(Vector3.UP)*width*0.5
		a-=u*extend
		b+=u*extend
		quad(a-v,a+v,b+v,b-v,Vector3.UP,col)
	func draw(parent:Node3D,mat:Material,shadows:=false)->void:
		if points.is_empty():return
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=points
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_COLOR]=colors
		var geo:=ArrayMesh.new()
		geo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var view:=MeshInstance3D.new()
		view.mesh=geo
		view.material_override=mat
		if not shadows:view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(view)

const STOPS := [
	["Hatirjheel Link Road",START,ANGLE],
	["Tejgaon Link Road",Vector3(-2124.33,0.82,-593.41),1.3761],
	["Farmgate",Vector3(-2341.07,0.82,83.14),0.3519],
	["Kawran Bazar",Vector3(-1954.01,0.82,797.82),0.4034],
	["Amphitheatre approach",Vector3(-61.59,0.82,-1389.73),1.9723],
	["Rampura",Vector3(891.66,0.82,-1005.43),1.4235],
	["Banasree",Vector3(1937.16,0.82,-513.11),-1.8671]
]

func _lakeside()->void:
	# Schematic stepped seating on the mapped amphitheatre grounds.
	var batch:=Batch.new()
	var pivot:=Vector3(49,0,-1338)
	for j in range(12):
		var r:=12.0+j*2.25
		var high:float=0.4+j*0.48
		for i in range(30):
			var a:=Vector3.FORWARD.rotated(Vector3.UP,0.42+i*0.049)
			var b:=Vector3.FORWARD.rotated(Vector3.UP,0.42+(i+1)*0.049)
			var p:=pivot+Vector3.UP*high
			batch.quad(p+a*r,p+b*r,p+b*(r+2.25),p+a*(r+2.25),Vector3.UP,Color("ddc4a4") if j%2==0 else Color("b97b62"))
			batch.quad(p+a*r,p+b*r,p+b*r-Vector3.UP*0.5,p+a*r-Vector3.UP*0.5,-a,Color("8f5e4c"))
	batch.draw(self,_details,true)
	var deck:=MeshInstance3D.new()
	var disc:=CylinderMesh.new()
	disc.top_radius=11
	disc.bottom_radius=11
	disc.height=0.9
	deck.mesh=disc
	deck.position=pivot
	deck.material_override=_make_material(Color("c29269"),0.83)
	add_child(deck)
	for sign in [["হাতিরঝিল  /  HATIRJHEEL",Vector3(27,8,-1356)],["POLICE PLAZA",Vector3(325,52,-1543)],["BASHUNDHARA CITY",Vector3(-2280,70,860)],["SONARGAON",Vector3(-1870,55,1032)]]:
		var panel:=Label3D.new()
		panel.text=sign[0]
		panel.position=sign[1]
		panel.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		panel.font_size=48
		panel.pixel_size=0.029
		panel.modulate=Color("ffe8b5")
		panel.visibility_range_end=225
		add_child(panel)

func _create_local_dhaka_details()->void:
	_create_fountain()
	_create_tea_stall(Vector3(START.x+10.0,0.0,START.z+7.0),ANGLE)
	_create_bangla_sign("হাতিরঝিল","HATIRJHEEL",Vector3(START.x+14.0,0.0,START.z-12.0),ANGLE)
	_create_bangla_sign("ঢাকা","DHAKA",Vector3(795.0,0.0,-1020.0),1.42)
	_create_bangla_sign("কাওরান বাজার","KARWAN BAZAR",Vector3(-1945.0,0.0,812.0),0.4)
	_create_parked_vehicle("CNG AUTO-RICKSHAW",Vector3(-2335.0,0.0,95.0),0.35)
	_create_parked_vehicle("CYCLE RICKSHAW",Vector3(-1865.0,0.0,815.0),0.4)
	_create_parked_vehicle("CITY BUS",Vector3(910.0,0.0,-1000.0),1.42)
	_create_traffic_actors()
	_create_pedestrian(Vector3(START.x+12.0,0.0,START.z+4.0),Color("b8644e"))
	_create_pedestrian(Vector3(START.x+14.0,0.0,START.z+3.0),Color("527b68"))
	_create_water_taxi()

func _create_fountain()->void:
	var fountain:=Node3D.new()
	fountain.name="HatirjheelDecorativeFountain"
	fountain.position=Vector3(49.0,0.44,-1338.0)
	add_child(fountain)
	var stone:=_make_material(Color("d0b596"),0.84)
	var basin:=CylinderMesh.new()
	basin.top_radius=2.7
	basin.bottom_radius=2.7
	basin.height=0.24
	basin.radial_segments=24
	_add_mesh(fountain,"StoneBasin",basin,Vector3(0,0.12,0),stone)
	var water:=CylinderMesh.new()
	water.top_radius=2.48
	water.bottom_radius=2.48
	water.height=0.08
	water.radial_segments=24
	_add_mesh(fountain,"BasinWater",water,Vector3(0,0.28,0),_make_material(Color("287c85"),0.3))
	var jet:=CylinderMesh.new()
	jet.top_radius=0.11
	jet.bottom_radius=0.22
	jet.height=1.6
	jet.radial_segments=8
	_add_mesh(fountain,"CentralJet",jet,Vector3(0,1.1,0),_make_material(Color("6bc9d0"),0.26))
	var crown:=SphereMesh.new()
	crown.radius=0.34
	crown.height=0.68
	_add_mesh(fountain,"WaterCrown",crown,Vector3(0,1.95,0),_make_material(Color("76d8d6"),0.25))
	for index in range(8):
		var angle:=TAU*float(index)/8.0
		var spray:=CylinderMesh.new()
		spray.top_radius=0.035
		spray.bottom_radius=0.09
		spray.height=0.82
		var position:=Vector3(cos(angle)*1.5,0.69,sin(angle)*1.5)
		_add_mesh(fountain,"Jet_%02d"%index,spray,position,_make_material(Color("73c9ce"),0.3))

func _create_tea_stall(position:Vector3,yaw:float)->void:
	var stall:=Node3D.new()
	stall.name="DhakaTeaStall"
	stall.position=position
	stall.rotation.y=yaw
	add_child(stall)
	var wood:=_make_material(Color("78543d"),0.9)
	var tea_green:=_make_material(Color("21694d"),0.82)
	var canvas:=_make_material(Color("ddb95e"),0.84)
	_add_box(stall,"Counter",Vector3(2.2,0.85,0.8),Vector3(0,0.55,0),wood)
	_add_box(stall,"CounterFront",Vector3(2.15,0.58,0.06),Vector3(0,0.55,-0.43),tea_green)
	_add_box(stall,"BackWall",Vector3(2.3,1.75,0.12),Vector3(0,1.3,0.38),wood)
	_add_box(stall,"Roof",Vector3(2.7,0.16,1.8),Vector3(0,2.25,-0.05),canvas)
	for x in [-1.12,1.12]:
		_add_box(stall,"RoofPost",Vector3(0.09,2.2,0.09),Vector3(x,1.12,-0.62),wood)
	var sign:=Label3D.new()
	sign.text="চা  •  TEA"
	sign.position=Vector3(0,1.74,0.3)
	sign.font_size=42
	sign.pixel_size=0.012
	sign.modulate=Color("fff0c1")
	sign.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stall.add_child(sign)
	for x in [-0.48,0.0,0.48]:
		var cup:=CylinderMesh.new()
		cup.top_radius=0.08
		cup.bottom_radius=0.06
		cup.height=0.14
		_add_mesh(stall,"TeaCup",cup,Vector3(x,1.06,-0.2),_make_material(Color("e7ddc5"),0.7))

func _create_bangla_sign(bangla:String,english:String,position:Vector3,yaw:float)->void:
	var sign:=Node3D.new()
	sign.name="BangladeshRoadSign"
	sign.position=position
	sign.rotation.y=yaw
	add_child(sign)
	var board_material:=_make_material(Color("17543f"),0.75)
	_add_box(sign,"SignBoard",Vector3(3.2,1.12,0.14),Vector3(0,2.65,0),board_material)
	for x in [-1.3,1.3]:
		_add_box(sign,"Post",Vector3(0.1,2.7,0.1),Vector3(x,1.35,0),_make_material(Color("686c64"),0.8))
	var local_label:=Label3D.new()
	local_label.text=bangla
	local_label.position=Vector3(0,2.78,0.09)
	local_label.font_size=44
	local_label.pixel_size=0.009
	local_label.modulate=Color("fff1c8")
	local_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	sign.add_child(local_label)
	var latin_label:=Label3D.new()
	latin_label.text=english
	latin_label.position=Vector3(0,2.4,0.09)
	latin_label.font_size=22
	latin_label.pixel_size=0.009
	latin_label.modulate=Color("d4e9d8")
	latin_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	sign.add_child(latin_label)

func _create_parked_vehicle(kind:String,position:Vector3,yaw:float)->Node3D:
	var vehicle:=Node3D.new()
	vehicle.name=kind.replace(" ","")
	vehicle.position=position+Vector3.UP*0.03
	vehicle.rotation.y=yaw
	add_child(vehicle)
	var rubber:=_make_material(Color("202629"),0.92)
	var glass:=_make_material(Color("79aeb0"),0.3)
	if kind=="CNG AUTO-RICKSHAW":
		var green:=_make_material(Color("59a94f"),0.72)
		_add_box(vehicle,"Chassis",Vector3(1.38,0.48,1.9),Vector3(0,0.73,0),green)
		_add_box(vehicle,"PassengerCabin",Vector3(1.28,0.85,1.15),Vector3(0,1.38,0.18),green)
		_add_box(vehicle,"Roof",Vector3(1.42,0.13,1.34),Vector3(0,1.88,0.12),_make_material(Color("e4c743"),0.7))
		_add_box(vehicle,"FrontWindshield",Vector3(1.08,0.48,0.05),Vector3(0,1.5,-0.42),glass)
		_add_vehicle_wheel(vehicle,Vector3(0,0.38,-0.92),0.3,rubber)
		_add_vehicle_wheel(vehicle,Vector3(-0.57,0.38,0.62),0.3,rubber)
		_add_vehicle_wheel(vehicle,Vector3(0.57,0.38,0.62),0.3,rubber)
	elif kind=="CYCLE RICKSHAW":
		var red:=_make_material(Color("bd4141"),0.75)
		var gold:=_make_material(Color("e5bd4a"),0.7)
		_add_box(vehicle,"Frame",Vector3(0.12,0.15,1.8),Vector3(0,0.54,0.1),gold)
		_add_box(vehicle,"PassengerSeat",Vector3(1.15,0.42,0.9),Vector3(0,0.95,0.15),red)
		_add_box(vehicle,"Canopy",Vector3(1.35,0.1,1.12),Vector3(0,1.72,0.15),gold)
		_add_box(vehicle,"CanopySide",Vector3(0.06,0.52,0.94),Vector3(-0.62,1.43,0.15),red)
		_add_box(vehicle,"CanopySide",Vector3(0.06,0.52,0.94),Vector3(0.62,1.43,0.15),red)
		_add_vehicle_wheel(vehicle,Vector3(0,0.39,-1.05),0.34,rubber)
		_add_vehicle_wheel(vehicle,Vector3(-0.48,0.39,0.78),0.32,rubber)
		_add_vehicle_wheel(vehicle,Vector3(0.48,0.39,0.78),0.32,rubber)
	else:
		var bus_paint:=_make_material(Color("e5dfc7"),0.7)
		var stripe:=_make_material(Color("308054"),0.72)
		_add_box(vehicle,"BusBody",Vector3(2.25,2.25,6.6),Vector3(0,1.38,0),bus_paint)
		_add_box(vehicle,"BusLowerStripe",Vector3(2.28,0.42,6.62),Vector3(0,0.62,0),stripe)
		_add_box(vehicle,"Windshield",Vector3(1.85,0.68,0.06),Vector3(0,1.9,-3.34),glass)
		for side in [-1.0,1.0]:
			for window in range(5):
				var z:float=-2.2+float(window)*1.05
				_add_box(vehicle,"BusWindow",Vector3(0.04,0.64,0.84),Vector3(side*1.14,1.9,z),glass)
		for z in [-2.25,2.25]:
			_add_vehicle_wheel(vehicle,Vector3(-1.0,0.42,z),0.48,rubber)
			_add_vehicle_wheel(vehicle,Vector3(1.0,0.42,z),0.48,rubber)
	return vehicle

func _create_traffic_actors()->void:
	_add_traffic_actor(
		"CNG AUTO-RICKSHAW",
		["tertiary"],
		"hatirjheel link",
		7.8,
		0.2
	)
	_add_traffic_actor(
		"CYCLE RICKSHAW",
		["residential","unclassified","tertiary"],
		"",
		3.8,
		0.52
	)
	_add_traffic_actor(
		"CITY BUS",
		["primary","secondary","trunk"],
		"",
		6.5,
		0.78
	)

func _add_traffic_actor(
	kind:String,
	highway_classes:Array[String],
	name_filter:String,
	speed:float,
	start_fraction:float
)->void:
	var selected:Dictionary={}
	for route in _traffic_routes:
		var highway:=String(route["highway"])
		var title:=String(route["name"]).to_lower()
		if not highway_classes.has(highway) or float(route["width"])<4.5:
			continue
		if not name_filter.is_empty() and not title.contains(name_filter):
			continue
		if kind=="CYCLE RICKSHAW" and float(route["width"])>8.0:
			continue
		if kind=="CITY BUS" and float(route["width"])<7.0:
			continue
		selected=route
		break
	if selected.is_empty():return
	var line:PackedVector3Array=selected["line"]
	var length:=float(selected["length"])
	var initial:=_sample_route(line,length*start_fraction)
	var direction:Vector3=initial["direction"]
	var actor:=_create_parked_vehicle(kind,initial["position"],atan2(-direction.x,-direction.z))
	actor.name="Traffic_%s"%kind.replace(" ","_")
	actor.set_meta("traffic_kind",kind)
	_traffic_actors.append({
		"node":actor,
		"line":line,
		"length":length,
		"distance":length*start_fraction,
		"width":float(selected["width"]),
		"speed":speed,
	})

func _route_length(line:PackedVector3Array)->float:
	var total:=0.0
	for index in range(1,line.size()):
		total+=line[index-1].distance_to(line[index])
	return total

func _sample_route(line:PackedVector3Array,distance:float)->Dictionary:
	var remaining:=distance
	for index in range(1,line.size()):
		var start:=line[index-1]
		var finish:=line[index]
		var segment_length:=start.distance_to(finish)
		if segment_length<0.001:continue
		if remaining<=segment_length or index==line.size()-1:
			var direction:Vector3=(finish-start).normalized()
			return {
				"position":start.lerp(finish,clampf(remaining/segment_length,0.0,1.0)),
				"direction":direction,
			}
		remaining-=segment_length
	return {"position":line[0],"direction":Vector3.FORWARD}

func _update_traffic(delta:float)->void:
	for actor_state in _traffic_actors:
		var actor:Node3D=actor_state["node"]
		if not is_instance_valid(actor):continue
		var line:PackedVector3Array=actor_state["line"]
		var route_length:=float(actor_state["length"])
		var travel_distance:=fposmod(
			float(actor_state["distance"])+float(actor_state["speed"])*delta,
			route_length*2.0
		)
		actor_state["distance"]=travel_distance
		var forward:=travel_distance<=route_length
		var route_distance:=travel_distance if forward else route_length*2.0-travel_distance
		var sample:=_sample_route(line,route_distance)
		var direction:Vector3=sample["direction"] if forward else -sample["direction"]
		var side:=direction.cross(Vector3.UP).normalized()
		var left_lane:= -side*minf(1.7,float(actor_state["width"])*0.22)
		var position:Vector3=sample["position"]+left_lane+Vector3.UP*0.03
		actor.global_transform=Transform3D(Basis.looking_at(direction,Vector3.UP),position)

func get_traffic_test_data()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for actor_state in _traffic_actors:
		var actor:Node3D=actor_state["node"]
		if not is_instance_valid(actor):continue
		result.append({
			"name":String(actor.get_meta("traffic_kind","")),
			"position":actor.global_position,
			"speed":float(actor_state["speed"]),
			"lane_offset":minf(1.7,float(actor_state["width"])*0.22),
		})
	return result

func _add_vehicle_wheel(parent:Node3D,position:Vector3,radius:float,material:Material)->void:
	var wheel:=CylinderMesh.new()
	wheel.top_radius=radius
	wheel.bottom_radius=radius
	wheel.height=0.18
	wheel.radial_segments=12
	var view:=MeshInstance3D.new()
	view.name="Wheel"
	view.mesh=wheel
	view.position=position
	view.rotation.z=PI*0.5
	view.material_override=material
	parent.add_child(view)

func _create_pedestrian(position:Vector3,clothes:Color)->void:
	var person:=Node3D.new()
	person.name="LocalPedestrian"
	person.position=position
	add_child(person)
	var body:=CapsuleMesh.new()
	body.radius=0.22
	body.height=1.22
	_add_mesh(person,"Body",body,Vector3(0,0.8,0),_make_material(clothes,0.9))
	var head:=SphereMesh.new()
	head.radius=0.17
	head.height=0.34
	_add_mesh(person,"Head",head,Vector3(0,1.55,0),_make_material(Color("9b7052"),0.88))

func _create_water_taxi()->void:
	var position:=Vector3(225.0,-0.02,-1250.0)
	if not in_water(position):return
	_water_taxi=Node3D.new()
	_water_taxi.name="HatirjheelWaterTaxi"
	add_child(_water_taxi)
	var hull:=_make_material(Color("d69c43"),0.5)
	var cabin:=_make_material(Color("315c63"),0.46)
	_add_box(_water_taxi,"BoatHull",Vector3(1.45,0.38,5.0),Vector3(0,0.12,0),hull)
	_add_box(_water_taxi,"PassengerCabin",Vector3(1.15,0.72,1.7),Vector3(0,0.64,-0.25),cabin)
	_add_box(_water_taxi,"Canopy",Vector3(1.3,0.12,1.9),Vector3(0,1.06,-0.25),_make_material(Color("e6e1d1"),0.6))
	_water_taxi.position=position

func _add_box(parent:Node3D,label:String,dimensions:Vector3,position:Vector3,material:Material)->void:
	var mesh:=BoxMesh.new()
	mesh.size=dimensions
	_add_mesh(parent,label,mesh,position,material)

func _add_mesh(parent:Node3D,label:String,mesh:Mesh,position:Vector3,material:Material)->void:
	var instance:=MeshInstance3D.new()
	instance.name=label
	instance.mesh=mesh
	instance.position=position
	instance.material_override=material
	parent.add_child(instance)

func get_map_bounds() -> Rect2:
	return LIMIT

func get_map_atlas() -> Texture2D:
	return MAP_ATLAS

func get_default_spawn_transform() -> Transform3D:
	var origin := START
	if not road_graph.is_empty():
		var road := _nearest_road_spawn(START)
		if not road.is_empty():
			origin.y += road.position.y
	return Transform3D(Basis(Vector3.UP, ANGLE), origin)

func get_start_locations() -> Array[Dictionary]:
	var starts: Array[Dictionary] = []
	for stop in STOPS:
		starts.append({
			"name": String(stop[0]),
			"transform": get_default_spawn_transform() if stop[1] == START else Transform3D(Basis(Vector3.UP, float(stop[2])), stop[1]),
		})
	return starts

func get_safe_vehicle_spawn_transform(requested_position: Vector3, requested_yaw: float) -> Transform3D:
	if not requested_position.is_finite() or in_water(requested_position):
		return get_default_spawn_transform()
	var requested_spawn := _nearest_road_spawn(requested_position)
	if not requested_spawn.is_empty() and float(requested_spawn["distance"]) <= 42.0:
		var road_position: Vector3 = requested_spawn["position"]
		var spawn_yaw := wrapf(requested_yaw, -PI, PI) if is_finite(requested_yaw) else ANGLE
		return Transform3D(
			Basis(Vector3.UP, spawn_yaw),
			road_position + Vector3.UP * 0.82
		)
	return get_default_spawn_transform()

func _nearest_road_spawn(position: Vector3) -> Dictionary:
	if not position.is_finite():
		return {}
	var horizontal_position := Vector2(position.x, position.z)
	var nearest: Dictionary = {}
	var nearest_distance := INF
	for route in road_graph:
		for index in range(1, route.size()):
			var start: Vector3 = route[index - 1]
			var finish: Vector3 = route[index]
			var horizontal_start := Vector2(start.x, start.z)
			var horizontal_line := Vector2(finish.x - start.x, finish.z - start.z)
			if horizontal_line.length_squared() < 0.0001:
				continue
			var amount := clampf(
				(horizontal_position - horizontal_start).dot(horizontal_line) / horizontal_line.length_squared(),
				0.0,
				1.0
			)
			var road_position := start.lerp(finish, amount)
			if in_water(road_position):
				continue
			var distance := horizontal_position.distance_to(Vector2(road_position.x, road_position.z))
			if distance < nearest_distance:
				nearest = {"position": road_position, "distance": distance}
				nearest_distance = distance
	return nearest

func _ready()->void:
	_create_environment()
	_create_road_materials()
	_create_rain()
	_lamps=_make_material(Color("ffdda4"),0.4,true)
	_paint.vertex_color_use_as_albedo=true
	_details.vertex_color_use_as_albedo=true
	_park.albedo_color=Color("526b3e")
	for mat:StandardMaterial3D in [_paint,_details,_park]:
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_facade.shader.code=_facade.shader.code.replace("shader_type spatial;","shader_type spatial;\nrender_mode cull_disabled;")
	_asphalt_material.shader.code=_asphalt_material.shader.code.replace("shader_type spatial;","shader_type spatial;\nrender_mode cull_disabled;")
	_water=ShaderMaterial.new()
	_water.shader=Shader.new()
	_water.shader.code="""
shader_type spatial;
render_mode cull_disabled;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
void fragment(){
	float wave=sin(dot(p,vec2(1.2,2.7))+TIME*1.7)*sin(dot(p,vec2(.85,-.91))+TIME);
	ALBEDO=mix(vec3(.015,.105,.14),vec3(.055,.32,.36),.47+.30*wave);
	ROUGHNESS=.26+.08*wave;
	METALLIC=.19;
}
"""
	_shore=MAP_SHORE.get_image()
	if _shore.is_compressed():_shore.decompress()
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/hatirjheel/dhaka.json"))
	_districts=data.places
	_flat_base()
	_lakeside()
	_polygons(data.green,-0.052,_park)
	_polygons(data.water,-0.034,_water)
	for row in data.roads:
		var line:=_line(row[6],0.0)
		var is_bridge:bool = int(row[4]) == 1
		if is_bridge:
			line = _elevate_bridge(line, String(row[3]))
			_create_bridge_collision(line, float(row[2]))
		else:
			var route_length:=_route_length(line)
			if route_length>=250.0 and int(row[5])!=1:
				_traffic_routes.append({
					"name":String(row[3]),
					"highway":String(row[1]),
					"width":float(row[2]),
					"line":line,
					"length":route_length,
				})
		road_graph.append(line)
		_street(line,row[2],is_bridge,row[3])
	for row in data.paths:
		_street(_line(row,-0.02),1.7,false,"",1)
	for row in data.rails:
		_street(_line(row,-0.012),2.0,false,"",2)
	for bucket in _ways.values():
		bucket[0].draw(self,_asphalt_material)
		bucket[1].draw(self,_paint)
	_ways.clear()
	for b in data.buildings:
		generated_building_count += 1
		var key:=_cell(Vector3(b[3][0],0,b[3][1]))
		if not _buckets.has(key):_buckets[key]=[]
		_buckets[key].append(b)
	for kind in ["trees","lamps"]:
		for item in data[kind]:
			var p:=Vector3(item[0],0,item[1])
			var key:=_cell(p)
			if not _objects.has(key):_objects[key]=[]
			_objects[key].append([kind,p])
	_create_local_dhaka_details()
	_refresh(START)
	set_conditions(time_of_day,weather)

func _cell(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func _flat_base()->void:
	var body:=StaticBody3D.new()
	body.name="ContinuousRoadBed"
	body.set_meta("surface","asphalt")
	var cs:=CollisionShape3D.new()
	cs.shape=WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(5700,3900)
	var base:=MeshInstance3D.new()
	base.mesh=mesh
	base.position=Vector3(-280,-0.067,-440)
	base.material_override=_make_material(Color("707963"),0.98)
	add_child(base)

func _line(raw:Array,y:float)->PackedVector3Array:
	var result:=PackedVector3Array()
	for i in range(0,raw.size(),2):
		result.append(Vector3(raw[i],y,raw[i+1]))
	return result

func _elevate_bridge(source:PackedVector3Array,title:String)->PackedVector3Array:
	if source.size()<2:return source
	var source_length:=0.0
	for i in range(1,source.size()):
		source_length+=source[i-1].distance_to(source[i])
	if source_length<1.0:return source
	var lower_title:=title.to_lower()
	var target_height:=8.0 if ("flyover" in lower_title or "expressway" in lower_title or "loop" in lower_title) else 4.0
	var deck_height:=minf(target_height,source_length*0.02)
	var ramp_length:=minf(source_length*0.42,deck_height/0.055)
	var result:=PackedVector3Array()
	var distance_along:=0.0
	for segment in range(1,source.size()):
		var start:=source[segment-1]
		var finish:=source[segment]
		var segment_length:=start.distance_to(finish)
		if segment_length<0.01:continue
		var steps:=maxi(1,ceili(segment_length/16.0))
		for sample in range(steps+1):
			if segment>1 and sample==0:continue
			var amount:=float(sample)/float(steps)
			var distance:=distance_along+segment_length*amount
			var ramp_progress:=clampf(minf(distance,source_length-distance)/ramp_length,0.0,1.0)
			var smooth_ramp:=ramp_progress*ramp_progress*(3.0-2.0*ramp_progress)
			var point:=start.lerp(finish,amount)
			point.y=deck_height*smooth_ramp
			result.append(point)
		distance_along+=segment_length
	_bridge_features.append({
		"name":title,
		"length":source_length,
		"deck_height":deck_height,
		"segments":maxi(0,result.size()-1),
		"center_position":result[floori(float(result.size())/2.0)],
	})
	bridge_feature_count+=1
	maximum_bridge_deck_height=maxf(maximum_bridge_deck_height,deck_height)
	return result

func _create_bridge_collision(line:PackedVector3Array,width:float)->void:
	var body:=StaticBody3D.new()
	body.name="BridgeDeck_%03d"%bridge_feature_count
	body.set_meta("surface","asphalt")
	add_child(body)
	for i in range(1,line.size()):
		var a:=line[i-1]
		var b:=line[i]
		var direction:=b-a
		var length:=direction.length()
		if length<0.05:continue
		direction/=length
		var side:=direction.cross(Vector3.UP).normalized()
		var up:=side.cross(direction).normalized()
		var basis:=Basis(side,up,-direction)
		var middle:Vector3=(a+b)*0.5
		var deck:=BoxShape3D.new()
		deck.size=Vector3(maxf(width,3.0),0.42,length+0.12)
		var deck_shape:=CollisionShape3D.new()
		deck_shape.shape=deck
		deck_shape.transform=Transform3D(basis,middle-up*0.21)
		body.add_child(deck_shape)
		if width>=5.0:
			for side_sign in [-1.0,1.0]:
				var rail:=BoxShape3D.new()
				rail.size=Vector3(0.16,0.8,length+0.12)
				var rail_shape:=CollisionShape3D.new()
				rail_shape.shape=rail
				var rail_center:Vector3=middle+side*(side_sign*(width*0.5-0.1))+up*0.55
				rail_shape.transform=Transform3D(basis,rail_center)
				body.add_child(rail_shape)

func get_bridge_test_data()->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for feature in _bridge_features:
		result.append(feature.duplicate(true))
	return result

func _cap(batch:Batch,points:PackedVector3Array,color:Color)->void:
	var flat:=PackedVector2Array()
	for p in points:flat.append(Vector2(p.x,p.z))
	var ids:=Geometry2D.triangulate_polygon(flat)
	for j in range(0,ids.size(),3):
		batch.tri(points[ids[j]],points[ids[j+1]],points[ids[j+2]],Vector3.UP,color)

func _polygons(shapes:Array,y:float,mat:Material)->void:
	var batch:=Batch.new()
	for poly in shapes:_cap(batch,_line(poly,y),Color.WHITE)
	batch.draw(self,mat)

func _street(line:PackedVector3Array,w:float,bridge:bool,title:String,kind:=0)->void:
	var phase:=0.0
	for j in range(1,line.size()):
		var a:=line[j-1]
		var b:=line[j]
		var dist:=a.distance_to(b)
		if dist<0.02:continue
		var key:=_cell((a+b)*0.5)
		if not _ways.has(key):_ways[key]=[Batch.new(),Batch.new()]
		var road:Batch=_ways[key][0]
		var marks:Batch=_ways[key][1]
		var dir:Vector3=(b-a)/dist
		var side:=dir.cross(Vector3.UP)
		if kind>0:
			marks.ribbon(a,b,w,Color("c6b69d") if kind==1 else Color("655b4c"),0.12)
			if kind==2:
				for s in [-0.61,0.61]:
					var delta:Vector3=side*s+Vector3.UP*0.004
					marks.ribbon(a+delta,b+delta,0.11,Color("b0ada6"))
			continue
		road.ribbon(a,b,w,Color.WHITE,minf(w*0.21,dist*0.5))
		if w>=6.5:
			var k:=phase
			while k<dist:
				var start:=a+dir*k+Vector3.UP*0.024
				marks.ribbon(start,start+dir*minf(3.0,dist-k),0.14,Color("f4ead3"))
				k+=8.0
			phase=k-dist
			if "hatir" in title.to_lower() or bridge:
				for s in [-1,1]:
					var off:Vector3=side*s*(w/2-0.25)+Vector3.UP*0.019
					marks.ribbon(a+off,b+off,0.12,Color("ebd080"))
		if bridge and ("hatir" in title.to_lower() or "Modhubag" in title) and not ("Flyover" in title or "Loop" in title):
			for s in [-1,1]:
				var v:Vector3=side*s*(w*0.5-0.05)
				var up:=Vector3.UP
				marks.quad(a+v,b+v,b+v+up*0.38,a+v+up*0.38,side,Color("c7bfae"))
				marks.quad(a+v+up*0.92,b+v+up*0.92,b+v+up,a+v+up,side,Color("e5e3cd"))
				for l in range(0,int(dist),3):
					var p:=a+v+dir*l
					marks.quad(p,p+dir*0.12,p+dir*0.12+up,p+up,side,Color("4d6b68"))

func _refresh(p:Vector3)->void:
	var here:=_cell(p)
	if here==_last:return
	_last=here
	for k:Vector2i in _loaded.keys():
		if k.distance_to(here)>3.7:
			active_tree_collision_count-=int(_loaded[k].get_meta("trees",0))
			_loaded[k].queue_free()
			_loaded.erase(k)
	for x in range(-3,4):
		for z in range(-3,4):
			var k:=here+Vector2i(x,z)
			if k.distance_to(here)<=3.2 and not _loaded.has(k):_build(k)

func _build(key:Vector2i)->void:
	var group:=StaticBody3D.new()
	group.name="Block_%d_%d"%[key.x,key.y]
	add_child(group)
	_loaded[key]=group
	var faces:=Batch.new()
	var solids:=PackedVector3Array()
	var palette:=[Color("d2b49a"),Color("c79276"),Color("b8c0bc"),Color("ded2af"),Color("a9b7b1"),Color("c6c0a9"),Color("b68063")]
	for row in _buckets.get(key,[]):
		var ring:=_line(row[3],0.0)
		var rise:=Vector3.UP*float(row[1])
		var col:Color=palette[int(row[0])%palette.size()]
		var top:=PackedVector3Array()
		for i in range(ring.size()):
			var a:=ring[i-1]
			var b:=ring[i]
			top.append(b+rise)
			var normal:Vector3=(b-a).cross(Vector3.UP).normalized()
			col.a=0.1 if row[1]>28 else 0.3
			faces.quad(a,b,b+rise,a+rise,normal,col)
			for corner:Vector3 in [a,b,b+rise,a,b+rise,a+rise]:
				solids.append(corner)
		col.a=0.0
		_cap(faces,top,col.darkened(0.24))
	faces.draw(group,_facade,true)
	if not solids.is_empty():
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(solids)
		var cs:=CollisionShape3D.new()
		cs.shape=shape
		group.add_child(cs)
	var count:=0
	var logs:Array[Transform3D]=[]
	var leaves:Array[Transform3D]=[]
	var poles:Array[Transform3D]=[]
	var bulbs:Array[Transform3D]=[]
	for item in _objects.get(key,[]):
		var p:Vector3=item[1]
		var tree:bool=item[0]=="trees"
		var h:=3.15 if tree else 7.0
		var radius:=0.21 if tree else 0.09
		var t:=Transform3D(Basis.from_scale(Vector3(radius*2,h,radius*2)),p+Vector3.UP*h*0.5)
		if tree:
			count+=1
			logs.append(t)
			var scale:=1.4+fposmod(p.x,1.2)
			leaves.append(Transform3D(Basis.from_scale(Vector3(scale,scale*1.32,scale)),p+Vector3.UP*4.5))
		else:
			poles.append(t)
			bulbs.append(Transform3D(Basis.from_scale(Vector3(0.56,0.22,1.25)),p+Vector3.UP*h))
		var cs:=CollisionShape3D.new()
		var cyl:=CylinderShape3D.new()
		cyl.radius=radius
		cyl.height=h
		cs.shape=cyl
		cs.position=t.origin
		group.add_child(cs)
	group.set_meta("trees",count)
	active_tree_collision_count+=count
	var crown:=SphereMesh.new()
	crown.radius=1
	crown.height=2
	crown.radial_segments=7
	crown.rings=4
	_instances(group,logs,_unit_cylinder_mesh(),_make_material(Color("705239"),0.93))
	_instances(group,leaves,crown,_make_material(Color("40764c"),0.92))
	_instances(group,poles,_unit_cylinder_mesh(),_make_material(Color("474d49"),0.82))
	_instances(group,bulbs,_unit_box_mesh(),_lamps)

func _instances(parent:Node3D,items:Array[Transform3D],mesh:Mesh,mat:Material)->void:
	if items.is_empty():return
	var multi:=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=mesh
	multi.instance_count=items.size()
	for i in range(items.size()):multi.set_instance_transform(i,items[i])
	var view:=MultiMeshInstance3D.new()
	view.multimesh=multi
	view.material_override=mat
	parent.add_child(view)

func district_at(p: Vector3) -> String:
	var point:=Vector2(p.x,p.z)
	if point.distance_to(Vector2(-511,-271))<145 or point.distance_to(Vector2(34,-1350))<135:return "HATIRJHEEL"
	var near:=INF
	var title:="DHAKA"
	for area in _districts:
		var q:Array=_districts[area]
		var d:=point.distance_to(Vector2(q[0],q[1]))
		if d<near:
			near=d
			title=area.to_upper()
	return title

func get_world_debug_stats() -> String:
	return "MAP HATIRJHEEL, DHAKA\nROAD FEATURES %d\nBUILDING PIECES %d\nBRIDGES %d / %.1f M\nACTIVE BLOCKS %d\nTREES %d\nTRAFFIC %d / LEFT-HAND LANE" % [
		road_graph.size(),
		generated_building_count,
		bridge_feature_count,
		maximum_bridge_deck_height,
		_loaded.size(),
		active_tree_collision_count,
		_traffic_actors.size(),
	]

func set_debug_visualization(on:bool)->void:
	_debug=on
	get_tree().debug_collisions_hint=on

func in_water(p:Vector3)->bool:
	var uv:Vector2=(Vector2(p.x,p.z)-LIMIT.position)/LIMIT.size
	if uv.x<0.0 or uv.y<0.0 or uv.x>=1.0 or uv.y>=1.0:return true
	var pixel:=Vector2i(uv*Vector2(_shore.get_size()))
	return _shore.get_pixelv(pixel).r>0.5

func _process(delta:float)->void:
	if cycle_enabled:
		time_of_day=fposmod(time_of_day+delta*cycle_speed/60.0,24.0)
		_apply_time()
	if is_instance_valid(_water_taxi):
		_water_taxi_clock+=delta*0.075
		_water_taxi.position=Vector3(225.0+sin(_water_taxi_clock)*75.0,-0.02,-1250.0)
		_water_taxi.rotation.y=0.0 if cos(_water_taxi_clock)>=0.0 else PI
	_update_traffic(delta)
	if not is_instance_valid(follow_target):return
	_rain.global_position=follow_target.global_position+Vector3.UP*7
	var p:=follow_target.global_position
	_refresh(p)
	_cooldown-=delta
	if _cooldown<0 and in_water(p) and follow_target.has_method("reset_to_safe_position"):
		follow_target.call("reset_to_safe_position")
		_cooldown=1.0

func set_conditions(hours: float, new_weather: String) -> void:
	time_of_day = fposmod(hours, 24.0)
	weather = new_weather
	_apply_time()
	if is_instance_valid(_rain):
		_rain.emitting = weather == "RAIN"
	conditions_changed.emit(time_of_day, weather)

func cycle_weather() -> void:
	var conditions := ["CLEAR", "OVERCAST", "RAIN", "FOG"]
	var current_index := conditions.find(weather)
	set_conditions(time_of_day, conditions[(current_index + 1) % conditions.size()])

func cycle_time() -> void:
	set_conditions(time_of_day + 5.5, weather)

func _create_environment() -> void:
	var world_environment := WorldEnvironment.new()
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("3b78b7")
	sky_material.sky_horizon_color = Color("e0bfa0")
	sky_material.ground_bottom_color = Color("353d43")
	sky_material.ground_horizon_color = Color("a1a39d")
	sky.sky_material = sky_material
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_environment.ambient_light_energy = 0.5
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.tonemap_exposure = 0.9
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("b7c8d0")
	_environment.fog_density = 0.0016
	_environment.fog_sky_affect = 0.18
	world_environment.environment = _environment
	add_child(world_environment)

	_sun = DirectionalLight3D.new()
	_sun.name = "SunAndMoon"
	_sun.rotation_degrees = Vector3(-42, -28, 0)
	_sun.light_energy = 0.95
	_sun.light_color = Color("ffe0b0")
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 145.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)

func _create_road_materials() -> void:
	_asphalt_material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	uniform float wet = 0.0;
	varying vec2 pos;
	void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz;}
	void fragment() {
		vec2 grain_uv = pos * 17.0;
		float grain = fract(sin(dot(floor(grain_uv), vec2(127.1, 311.7))) * 43758.5453);
		float variation = (grain - 0.5) * 0.018;
		float patch = smoothstep(0.82, 0.91, fract(sin(dot(floor(pos * 0.31), vec2(41.7, 289.1))) * 15731.7));
		ALBEDO = vec3(0.15,0.16,0.16)*(1.0-0.34*wet) + variation - patch * 0.012;
		ROUGHNESS = 0.92-wet*0.54;
	}
	"""
	_asphalt_material.shader = shader
	_sidewalk_material = _make_material(Color("777c79"), 0.91)

func _unit_box_mesh() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	return mesh

func _unit_cylinder_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	return mesh

func _create_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "LocalRain"
	_rain.amount = 950
	_rain.lifetime = 0.95
	_rain.emitting = false
	_rain.local_coords = true
	_rain.visibility_aabb = AABB(Vector3(-24, -18, -24), Vector3(48, 38, 48))
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.12, -1.0, 0.0)
	process.initial_velocity_min = 17.0
	process.initial_velocity_max = 24.0
	process.gravity = Vector3(0, -7, 0)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(18, 12, 18)
	_rain.process_material = process
	var drop := QuadMesh.new()
	drop.size = Vector2(0.018, 0.44)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.62, 0.82, 0.9, 0.52)
	drop.material = material
	_rain.draw_pass_1 = drop
	add_child(_rain)

func _apply_time() -> void:
	if not is_instance_valid(_environment) or not is_instance_valid(_sun):
		return
	var daylight := clampf((sin((time_of_day - 6.0) * TAU / 24.0) + 0.12) / 0.74, 0.0, 1.0)
	_facade.set_shader_parameter("night",1.0-daylight)
	_lamps.emission_energy_multiplier = 2.5*(1.0-daylight)
	_asphalt_material.set_shader_parameter("wet",1.0 if weather=="RAIN" else 0.0)
	var twilight := 1.0 - clampf(absf(time_of_day - 18.0) / 2.6, 0.0, 1.0)
	_sun.light_energy = lerpf(0.04, 0.92, daylight)
	_sun.light_color = Color("ffc483").lerp(Color("fff1d2"), daylight)
	_sun.rotation_degrees = Vector3(-lerpf(-12.0, 55.0, daylight), -28, 0)
	var sky_material := _environment.sky.sky_material as ProceduralSkyMaterial
	if sky_material != null:
		sky_material.sky_top_color = Color("172839").lerp(Color("3e82bd"), daylight)
		sky_material.sky_horizon_color = Color("745064").lerp(Color("e4c4a0"), daylight).lerp(Color("f19a62"), twilight * 0.55)
		_environment.sky.sky_material = sky_material
	_environment.ambient_light_energy = lerpf(0.18, 0.5, daylight)
	_environment.fog_light_color = Color("384957").lerp(Color("bfccd1"), daylight)
	_environment.fog_density = 0.0026 if weather == "FOG" else (0.0021 if weather == "OVERCAST" else 0.0015)
	if weather == "OVERCAST":
		_sun.light_energy *= 0.62
	elif weather == "RAIN":
		_sun.light_energy *= 0.48
		_environment.fog_density *= 1.18
	elif weather == "FOG":
		_sun.light_energy *= 0.72
		_environment.ambient_light_energy = 0.48
	conditions_changed.emit(time_of_day, weather)

func _make_material(color: Color, roughness: float, emissive: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emissive:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.8
	return material
