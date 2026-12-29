extends MapWorld
class_name WorldGenerator

const CITY_SEED := 4078
const ASPHALT := Color("30383b")
const PAINT := Color("e4dfc8")
const ROAD_SHOULDER_WIDTH := 0.75
const SIDEWALK_WIDTH := 1.7
const TREE_TRUNK_RADIUS := 0.26
const TREE_SAFETY_MARGIN := 1.0
const PLACEMENT_CELL_SIZE := 32.0
const COLLISION_CHUNK_SIZE := 128.0
const TREE_CHUNK_KEY_PREFIX := "tree_chunk_"
const DISTRICTS := [
	{"name": "CENTRAL HEIGHTS", "center": Vector2(0, 0), "radius": 210.0, "style": 0},
	{"name": "OLD HARBOR", "center": Vector2(-335, 130), "radius": 115.0, "style": 1},
	{"name": "WESTBROOK", "center": Vector2(-300, -230), "radius": 120.0, "style": 2},
	{"name": "NEON MARKET", "center": Vector2(310, -150), "radius": 115.0, "style": 3},
	{"name": "NORTH RIDGE", "center": Vector2(20, -390), "radius": 145.0, "style": 4},
	{"name": "SUNSET COAST", "center": Vector2(375, 260), "radius": 130.0, "style": 5},
]

var road_segments: Array[Dictionary] = []
var landmarks: Array[Dictionary] = []
var generation_seed := CITY_SEED
var vegetation_positions: Array[Vector3] = []
var vegetation_scales: Array[float] = []
var active_tree_collision_count := 0
var generated_building_count := 0
var _rng := RandomNumberGenerator.new()
var _environment: Environment
var _sun: DirectionalLight3D
var _rain: GPUParticles3D
var _lane_transforms: Array[Transform3D] = []
var _center_transforms: Array[Transform3D] = []
var _road_transforms: Array[Transform3D] = []
var _sidewalk_transforms: Array[Transform3D] = []
var _curb_transforms: Array[Transform3D] = []
var _streetlight_pole_transforms: Array[Transform3D] = []
var _streetlight_arm_transforms: Array[Transform3D] = []
var _streetlight_lamp_transforms: Array[Transform3D] = []
var _placement_zones: Array[Dictionary] = []
var _placement_cells: Dictionary = {}
var _placement_collision_chunks: Dictionary = {}
var _tree_collision_chunks: Dictionary = {}
var _debug_geometry: MeshInstance3D
var _asphalt_material: ShaderMaterial
var _sidewalk_material: StandardMaterial3D
var _road_count := 0

func _ready() -> void:
	_rng.seed = generation_seed
	_create_road_materials()
	_lamps = _make_material(Color("ffe1af"),0.45,true)
	_create_environment()
	_create_ground()
	_create_road_network()
	_create_districts()
	_create_landmarks()
	_create_city_furniture()
	_create_vegetation()
	_finalize_roads()
	_create_rain()
	set_conditions(time_of_day, weather)

func _process(delta: float) -> void:
	if cycle_enabled:
		time_of_day = fposmod(time_of_day + delta * cycle_speed / 60.0, 24.0)
		_apply_time()
	if is_instance_valid(follow_target) and is_instance_valid(_rain):
		_rain.global_position = follow_target.global_position + Vector3(0, 7, 0)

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

func get_nearest_landmark(position: Vector3) -> String:
	var nearest_name := "PORT ASTER"
	var nearest_distance := INF
	for landmark in landmarks:
		var point: Vector3 = landmark["position"]
		var distance := position.distance_to(point)
		if distance < nearest_distance:
			nearest_name = landmark["name"]
			nearest_distance = distance
	return nearest_name if nearest_distance < 80.0 else district_at(position)

func district_at(position: Vector3) -> String:
	var closest := "PORT ASTER OUTSKIRTS"
	var closest_distance := INF
	for district in DISTRICTS:
		var center: Vector2 = district["center"]
		var distance := Vector2(position.x, position.z).distance_to(center)
		if distance < closest_distance and distance < float(district["radius"]):
			closest = String(district["name"])
			closest_distance = distance
	return String(DISTRICTS[_neighborhood(position)].name) if closest=="PORT ASTER OUTSKIRTS" and absf(position.x)<510 and absf(position.z)<535 else closest

func get_map_bounds() -> Rect2:
	return Rect2(-600.0, -600.0, 1200.0, 1200.0)

func get_default_spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.82, 7.0))

func get_start_locations() -> Array[Dictionary]:
	return [{"name": "CENTRAL HEIGHTS", "transform": get_default_spawn_transform()}]

func get_safe_vehicle_spawn_transform(requested_position: Vector3, requested_yaw: float) -> Transform3D:
	if not requested_position.is_finite() or in_water(requested_position):
		return get_default_spawn_transform()
	var requested_spawn := _nearest_road_spawn(requested_position)
	var fallback_spawn := _nearest_road_spawn(Vector3(0.0, 0.0, 7.0))
	if fallback_spawn.is_empty():
		return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.82, 7.0))
	var selected_spawn := fallback_spawn
	var selected_yaw := _spawn_heading(fallback_spawn["direction"])
	if not requested_spawn.is_empty() and float(requested_spawn["distance"]) <= 42.0:
		selected_spawn = requested_spawn
		if is_finite(requested_yaw):
			selected_yaw = wrapf(requested_yaw, -PI, PI)
	var road_position: Vector3 = selected_spawn["position"]
	return Transform3D(
		Basis(Vector3.UP, selected_yaw),
		road_position + Vector3.UP * 0.82
	)

func get_active_collision_chunk_count() -> int:
	return _placement_collision_chunks.size()

func get_world_debug_stats() -> String:
	return "DISTRICT %s\nROAD SEGMENTS %d\nBUILDINGS %d\nTREES %d  /  TRUNK SHAPES %d\nACTIVE COLLISION CHUNKS %d (STATIC, NO STREAMING)\nTRAFFIC 0 (NOT IMPLEMENTED)" % [
		district_at(follow_target.global_position) if is_instance_valid(follow_target) else "PORT ASTER",
		road_segments.size(),
		generated_building_count,
		vegetation_positions.size(),
		active_tree_collision_count,
		get_active_collision_chunk_count(),
	]

func _nearest_road_spawn(position: Vector3) -> Dictionary:
	if not position.is_finite():
		return {}
	var horizontal_position := Vector2(position.x, position.z)
	var nearest: Dictionary = {}
	var nearest_distance := INF
	for segment in road_segments:
		var start: Vector3 = segment["start"]
		var finish: Vector3 = segment["end"]
		var horizontal_start := Vector2(start.x, start.z)
		var horizontal_finish := Vector2(finish.x, finish.z)
		var horizontal_line := horizontal_finish - horizontal_start
		if horizontal_line.length_squared() < 0.0001:
			continue
		var amount := clampf(
			(horizontal_position - horizontal_start).dot(horizontal_line) / horizontal_line.length_squared(),
			0.0,
			1.0
		)
		var road_position := start.lerp(finish, amount)
		var distance := horizontal_position.distance_to(Vector2(road_position.x, road_position.z))
		if distance < nearest_distance:
			var direction := Vector3(finish.x - start.x, 0.0, finish.z - start.z).normalized()
			nearest = {
				"position": road_position,
				"direction": direction,
				"distance": distance,
			}
			nearest_distance = distance
	return nearest

func _spawn_heading(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z) if direction.length_squared() > 0.0001 else 0.0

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
	_environment.ambient_light_energy = 0.62
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.tonemap_exposure = 1.0
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("b7c8d0")
	_environment.fog_density = 0.0016
	_environment.fog_sky_affect = 0.18
	world_environment.environment = _environment
	add_child(world_environment)

	_sun = DirectionalLight3D.new()
	_sun.name = "SunAndMoon"
	_sun.rotation_degrees = Vector3(-42, -28, 0)
	_sun.light_energy = 1.1
	_sun.light_color = Color("ffe0b0")
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 145.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(_sun)

func _create_ground() -> void:
	var terrain := StaticBody3D.new()
	terrain.name = "TerrainCollision"
	terrain.set_meta("surface", "grass")
	var shape := CollisionShape3D.new()
	var plane_shape := BoxShape3D.new()
	plane_shape.size = Vector3(1262,2,1150)
	shape.shape = plane_shape
	shape.position = Vector3(-119,-1.10,-125)
	terrain.add_child(shape)
	add_child(terrain)
	var ground := MeshInstance3D.new()
	ground.name = "PortAsterGround"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1262,1150)
	plane.subdivide_width = 100
	plane.subdivide_depth = 95
	ground.mesh = plane
	ground.position = Vector3(-119,-0.10,-125)
	var ground_material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	render_mode cull_back;
	void fragment() {
		vec2 cell = floor(UV * vec2(360.0, 340.0));
		float noise = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
		vec3 soil = mix(vec3(0.13, 0.19, 0.13), vec3(0.20, 0.25, 0.16), noise * 0.42);
		ALBEDO = soil;
		ROUGHNESS = 0.96;
	}
	"""
	ground_material.shader = shader
	ground.material_override = ground_material
	add_child(ground)

	var ocean := MeshInstance3D.new()
	ocean.name = "PortAsterBay"
	var water := PlaneMesh.new()
	water.size = Vector2(3500,3500)
	ocean.mesh = water
	ocean.position = Vector3(0,-1.7,0)
	var water_material := ShaderMaterial.new()
	var water_shader := Shader.new()
	water_shader.code = """
	shader_type spatial;
	render_mode cull_disabled;
	uniform float wave_scale = 0.065;
	void fragment() {
		vec2 p = UV * 168.0;
		float wave = sin(p.x + TIME * 0.38) * cos(p.y * 0.7 - TIME * 0.22);
		float glint = pow(max(0.0, wave), 7.0) * wave_scale;
		ALBEDO = mix(vec3(0.028, 0.14, 0.19), vec3(0.11, 0.28, 0.31), wave * 0.15 + 0.18);
		ROUGHNESS = 0.22;
		METALLIC = 0.2;
		EMISSION = vec3(0.04, 0.13, 0.15) * glint;
	}
	"""
	water_material.shader = water_shader
	ocean.material_override = water_material
	add_child(ocean)

# Intersections share graph vertices. Each street owns just the pavement
# between junctions. Horizontal rows own the junction squares.
const XS = [-480, -420, -335, -250, -165, -80, 0, 80, 165, 250, 335, 420, 490]
const ZS = [-430, -360, -275, -190, -105, 0, 105, 190, 275, 350, 390]
var _stripes: Array[Transform3D] = []
var _pavers: Array[Transform3D] = []
var _trees: Array[Vector3] = []
var _lamps: StandardMaterial3D
var _facade := BuildingFactory.city_material()

func _width(coord: int) -> float:
	if coord == 0:
		return 20.0
	if coord in [-480,490,-430,390,-250,250,190,-190]:
		return 14.0
	return 9.0

func _create_road_network() -> void:
	for x in XS:
		for z in ZS:
			var p := Vector3(x,0,z)
			var w := _width(x)
			var h := _width(z)
			_pave(p,w,h,0.0,"Junction")
			var i := XS.find(x)
			var j := ZS.find(z)
			if i+1 < XS.size() and not _greenway(x,z,true):
				var nx: int = XS[i+1]
				var label := "Aster Boulevard" if z == 0 else ("Coast Highway" if z == 390 else ("North Loop" if z == -430 else "District Street"))
				_block_link(p,Vector3(nx,0,z),h,w,_width(nx),label)
			if j+1 < ZS.size() and not _greenway(x,z,false):
				var nz: int = ZS[j+1]
				var label := "Civic Avenue" if x == 0 else ("Harbor Loop" if x == 490 else ("West Loop" if x == -480 else "District Street"))
				if x == -165 and z == -275:
					label = "North Ridge Tunnel"
				_block_link(p,Vector3(x,0,nz),w,h,_width(nz),label)
	# A covered gallery leaves the surface at road level instead of burying it under terrain.
	_register_exclusion_rect(Vector3(-165,0,-232),Vector2(10,31),"gallery")
	for side in [-1,1]:
		_add_box_prop(Vector3(-165+side*6.6,3,-232),Vector3(0.55,6,56),Color("727777"),"TunnelWall",true)
	_add_box_prop(Vector3(-165,6.3,-232),Vector3(14,0.7,56),Color("595f61"),"Gallery",true)
	for z in range(-257,-204,7):
		_add_box_prop(Vector3(-165,5.87,z),Vector3(6,0.13,0.32),PAINT,"TunnelStrip").material_override = _lamps
	_coastal_routes()
	_west_parkway()

# Short pedestrian links join adjoining parcels in residential and waterfront blocks.
# The rest of the grid stays on its original coordinates for existing save positions.
func _greenway(x:int,z:int,horizontal:bool) -> bool:
	var key := Vector2i(x,z)
	var plazas := [Vector2i(-420,-360),Vector2i(-335,-360),Vector2i(-250,-275),Vector2i(-420,-105),Vector2i(80,-360),Vector2i(165,-360),Vector2i(250,-105),Vector2i(335,-105),Vector2i(-420,105),Vector2i(-335,105),Vector2i(-420,275),Vector2i(-335,275),Vector2i(250,275),Vector2i(335,275),Vector2i(80,350),Vector2i(165,350)]
	var walks := [Vector2i(-335,-275),Vector2i(-335,-190),Vector2i(-80,-430),Vector2i(80,-430),Vector2i(165,-190),Vector2i(420,-360),Vector2i(420,-275),Vector2i(80,105),Vector2i(165,190),Vector2i(420,105),Vector2i(420,190),Vector2i(-335,190),Vector2i(-165,105),Vector2i(-165,190)]
	if not key in (plazas if horizontal else walks):
		return false
	var a := Vector3(x,0,z)
	var b := Vector3(XS[XS.find(x)+1],0,z) if horizontal else Vector3(x,0,ZS[ZS.find(z)+1])
	var yaw := PI/2 if horizontal else 0.0
	var length := a.distance_to(b)
	var axis := (b-a).normalized()
	var side := axis.cross(Vector3.UP)
	_pavers.append(_pose((a+b)*0.5-Vector3.UP*0.012,yaw,Vector3(3.2,1,length-11)))
	for t in [0.26,0.5,0.74]:
		for sign_value in [-1,1]:
			_trees.append(a.lerp(b,t)+side*3.45*sign_value)
	return true

func _link(a:Vector3,b:Vector3,w:float,label:String) -> void:
	road_graph.append(PackedVector3Array([a,b]))
	road_segments.append({"start":a,"end":b,"width":w,"name":label})
	_road_count += 1

func _pose(p:Vector3,yaw:float,size:Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(size),p)

func _pave(p:Vector3,w:float,length:float,yaw:float,label:String) -> void:
	_road_transforms.append(_pose(p,yaw,Vector3(w,1,length)))
	_create_road_collision(p,w,length,yaw,0,label)

func _block_link(a:Vector3,b:Vector3,w:float,head:float,tail:float,label:String) -> void:
	_link(a,b,w,label)
	var along := (b-a).normalized()
	var across := Vector3(along.z,0,-along.x)
	var yaw := atan2(along.x,along.z)
	var start := a+along*head*0.5
	var length := a.distance_to(b)-(head+tail)*0.5
	var mid := start+along*length*0.5
	_pave(mid,w,length,yaw,label)
	for s in [-1.0,1.0]:
		var side: Vector3 = across*s
		var edge:Vector3 = mid+side*w*0.5
		_sidewalk_transforms.append(_pose(edge+side*1.3+Vector3.UP*0.09,yaw,Vector3(2.6,1,length-0.02)))
		_curb_transforms.append(_pose(edge+side*0.11+Vector3.UP*0.045,yaw,Vector3(0.22,0.12,length)))
		_stripes.append(_pose(edge-side*0.33+Vector3.UP*0.014,yaw,Vector3(0.10,0.008,length-4)))
		if w >= 14.0:
			_center_transforms.append(_pose(mid+side*0.14+Vector3.UP*0.016,yaw,Vector3(1,1,(length-7)/4)))
		if length>36 and label != "North Ridge Tunnel":
			var lamp := edge+side*0.57+along*length*0.22
			_lamp(lamp,-side)
			_trees.append(edge+side*3.1-along*length*0.20)
	for n in range(6,int(length)-5,7):
		var stripe := start+along*n+Vector3.UP*0.014
		if w<14:
			_lane_transforms.append(Transform3D(Basis(Vector3.UP,yaw),stripe))
		else:
			for s in [-1,1]:
				_lane_transforms.append(Transform3D(Basis(Vector3.UP,yaw),stripe+across*w*0.25*s))
	if w>=14 or head>=14 or tail>=14:
		for t in [1.9,length-1.9]:
			for i in range(1,int(w)):
				_stripes.append(_pose(start+along*t+across*(i-w*0.5)+Vector3.UP*0.016,yaw,Vector3(0.46,0.008,2.45)))

func _lamp(p:Vector3,axis:Vector3) -> void:
	_register_exclusion_circle(p,0.55,"streetlight")
	var top := p+Vector3.UP*6.8
	var yaw := atan2(axis.x,axis.z)
	_streetlight_pole_transforms.append(_pose(p+Vector3.UP*3.4,0,Vector3(0.16,6.8,0.16)))
	_streetlight_arm_transforms.append(_pose(top+axis,yaw,Vector3(0.12,0.13,2.15)))
	_streetlight_lamp_transforms.append(_pose(top+axis*2.1,yaw,Vector3(0.46,0.18,0.9)))
	_add_chunked_cylinder_collision(p+Vector3.UP*3.4,0.09,6.8,false)

func _west_parkway() -> void:
	# Each traffic circle has four exact cardinal graph nodes. Approaches
	# terminate at the ring instead of routing through the island.
	var previous := Vector3(-480,0,-430)
	_route([previous,Vector3(-534,0,-430),Vector3(-570,0,-394)],10,"Foundry Parkway")
	previous = Vector3(-570,0,-394)
	for z in [-275,0,190]:
		var hub := Vector3(-570,0,z)
		var ring:Array[Vector3] = []
		for i in range(25):
			var angle := TAU*i/24.0
			ring.append(hub+Vector3(cos(angle),0,sin(angle)).snapped(Vector3.ONE*0.001)*18)
		_route(ring,10,"Roundabout")
		_route([previous,ring[18]],10,"Foundry Parkway")
		_route([ring[0],Vector3(-480,0,z)],10,"Mill Approach")
		previous = ring[6]
		_register_exclusion_circle(hub,25,"roundabout")
		_cylinder_prop(hub+Vector3.UP*0.13,11.7,0.46,Color("839854"),"GardenIsland")
		for s in [-1,1]:
			_add_box_prop(hub+Vector3(s*2,4,0),Vector3(1.2,8,1.2),Color("d87741"),"Sculpture",true)
		_add_box_prop(hub+Vector3.UP*8,Vector3(5.2,1,1.2),Color("f0cc7d"),"Crown")
	_route([previous,Vector3(-570,0,354),Vector3(-534,0,390),Vector3(-480,0,390)],10,"Foundry Parkway")
	for z in range(-360,351,31):
		for x in [-605,-530,-515]:
			_trees.append(Vector3(x,0,z))
	# A physical perimeter stops the vehicle before it reaches the water plane.
	for span in [[-750,-343],[-327,327],[343,511]]:
		_add_box_prop(Vector3((span[0]+span[1])*0.5,0.44,448),Vector3(span[1]-span[0],1.1,1),Color("bdb8a7"),"QuayEdge",true)
	_add_box_prop(Vector3(-739,0.65,-125),Vector3(2,1.6,1150),Color("77776b"),"WestWall",true)
	_add_box_prop(Vector3(-119,0.65,-576),Vector3(1262,1.6,2),Color("77776b"),"RidgeWall",true)
	_add_box_prop(Vector3(510,0.65,-513),Vector3(2,1.6,126),Color("77776b"),"NorthWall",true)

func _coastal_routes() -> void:
	# Sweeping northern bypass, with an connecting road to the viewpoint.
	var ridge: Array[Vector3] = []
	var curve := Curve3D.new()
	curve.add_point(Vector3(-335,0,-430),Vector3.ZERO,Vector3(0,0,-130))
	curve.add_point(Vector3(0,0,-535),Vector3(-105,0,0),Vector3(105,0,0))
	curve.add_point(Vector3(335,0,-430),Vector3(0,0,-170))
	for span in range(2):
		for i in range(16):
			ridge.append(curve.sample(span,i/16.0))
	ridge.append(curve.get_point_position(2))
	_route(ridge,10,"Ridge Road")
	_route([Vector3(0,0,-430),Vector3(0,0,-535)],10,"Lookout Drive")
	# Water begins at z=450. The viaduct runs parallel to the quay.
	_route([Vector3(-335,0,390),Vector3(-335,0,462),Vector3(-314,0,490),Vector3(-285,0,500),Vector3(-165,0,500),Vector3(0,0,500),Vector3(165,0,500),Vector3(285,0,500),Vector3(314,0,490),Vector3(335,0,462),Vector3(335,0,390)],14,"Port Aster Link")
	for x in [-235,235]:
		for s in [-1,1]:
			_add_box_prop(Vector3(x,13,500+s*7.5),Vector3(2,32,2),Color("ba5134"),"BridgePier",true)
		_add_box_prop(Vector3(x,28,500),Vector3(2,2,17),Color("ce6345"),"Gantry",true)
	for x in range(-275,280,55):
		_cylinder_prop(Vector3(x,-3.4,500),2,6,Color("767e7d"),"BridgeSupport")

func _route(points:Array[Vector3],w:float,label:String) -> void:
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		_link(a,b,w,label)
		var yaw := atan2(b.x-a.x,b.z-a.z)
		var mid := (a+b)*0.5
		var length := a.distance_to(b)
		var axis := (b-a).normalized()
		var side := Vector3(axis.z,0,-axis.x)
		var bridge := label == "Port Aster Link"
		_pave(mid-Vector3.UP*0.001,w,length+(7.0 if bridge else (4.3 if label=="Foundry Parkway" else 1.65)),yaw,label)
		for j in range(4,int(length)-1,8):
			_lane_transforms.append(Transform3D(Basis(Vector3.UP,yaw),a+axis*j+Vector3.UP*0.018))
		for s in [-1,1]:
			var edge:Vector3 = mid+side*(w*0.5-0.27)*s
			_stripes.append(_pose(edge+Vector3.UP*0.017,yaw,Vector3(0.13,0.008,length)))
			if bridge:
				var inset := 8.0 if a.z==390 or b.z==390 else 0.0
				var shift := axis*inset*0.5*(1 if a.z==390 else -1)
				var rail := _add_box_prop(edge+shift+Vector3.UP*0.48,Vector3(0.32,0.96,length-inset+0.4),Color("bdc2b9"),"BridgeRail")
				rail.rotation.y = yaw
				var body := StaticBody3D.new()
				var cs := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = rail.mesh.size
				cs.shape = box
				body.add_child(cs)
				rail.add_child(body)
		if bridge:
			_add_box_prop(mid-Vector3.UP*0.56,Vector3(w,0.95,length),Color("66747b"),"LinkDeck").rotation.y = yaw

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
		ALBEDO = vec3(0.104,0.119,0.13)*(1.0-0.42*wet) + variation - patch * 0.012;
		ROUGHNESS = 0.94-wet*0.59;
	}
	"""
	_asphalt_material.shader = shader
	_sidewalk_material = _make_material(Color("777c79"), 0.91)

func _create_road_collision(center: Vector3, width: float, length: float, yaw: float, pitch: float, label: String) -> void:
	var road := StaticBody3D.new()
	road.name = "Road_" + label.replace(" ", "")
	road.position = center
	road.position.y = -0.09
	road.rotation = Vector3(pitch, yaw, 0)
	road.set_meta("surface", "asphalt")
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.18, maxf(0.2, length))
	collision.shape = box
	road.add_child(collision)
	add_child(road)

func _finalize_roads() -> void:
	var road_plane := PlaneMesh.new()
	road_plane.size = Vector2.ONE
	_add_visual_multimesh("CityAsphalt", road_plane, _asphalt_material, _road_transforms)
	var sidewalk_plane := PlaneMesh.new()
	sidewalk_plane.size = Vector2.ONE
	_add_visual_multimesh("ConnectedSidewalks", sidewalk_plane, _sidewalk_material, _sidewalk_transforms)
	var curb_box := BoxMesh.new()
	curb_box.size = Vector3.ONE
	_add_visual_multimesh("RaisedConcreteCurbs", curb_box, _sidewalk_material, _curb_transforms)
	_add_marking_multimesh("LaneCenterMarkings", _lane_transforms, Vector3(0.13, 0.007, 4.0), _make_material(Color("e0ddc8"), 0.68))
	_add_marking_multimesh("BoulevardCenterLines", _center_transforms, Vector3(0.13, 0.007, 4.0), _make_material(Color("e5bd69"), 0.66))
	_add_visual_multimesh("StreetLightPoles", _unit_cylinder_mesh(), _make_material(Color("566165"), 0.62), _streetlight_pole_transforms)
	_add_visual_multimesh("StreetLightArms", _unit_box_mesh(), _make_material(Color("596569"), 0.62), _streetlight_arm_transforms)
	_add_visual_multimesh("StreetLightLamps", _unit_box_mesh(), _lamps, _streetlight_lamp_transforms)
	_add_visual_multimesh("Crosswalks",_unit_box_mesh(),_make_material(PAINT,0.85),_stripes)
	_add_visual_multimesh("Plaza",sidewalk_plane,_make_material(Color("a9a293"),0.92),_pavers)
	var road_graph_node := Node3D.new()
	road_graph_node.name = "ConnectedAsphaltNetwork"
	road_graph_node.set_meta("segment_count", _road_count)
	add_child(road_graph_node)

func _add_marking_multimesh(label: String, transforms: Array[Transform3D], dimensions: Vector3, material: Material) -> void:
	if transforms.is_empty():
		return
	var marking_mesh := BoxMesh.new()
	marking_mesh.size = dimensions
	_add_visual_multimesh(label,marking_mesh,material,transforms)

func _add_visual_multimesh(label:String,mesh:Mesh,material:Material,transforms:Array[Transform3D]) -> void:
	# Limit all-or-none culling to one neighbourhood per batch.
	var groups := {}
	for t in transforms:
		var key := Vector2i(floori(t.origin.x/240.0),floori(t.origin.z/240.0))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(t)
	for key in groups:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = groups[key].size()
		for i in range(batch.instance_count):
			batch.set_instance_transform(i,groups[key][i])
		var node := MultiMeshInstance3D.new()
		node.name = label+"_%d_%d" % [key.x,key.y]
		node.multimesh = batch
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if label in ["Crosswalks","LaneCenterMarkings","BoulevardCenterLines"]:
			node.visibility_range_end = 340.0
		add_child(node)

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

func _create_districts() -> void:
	for i in range(XS.size()-1):
		for j in range(ZS.size()-1):
			var x0:float = XS[i]+_width(XS[i])*0.5+5.5
			var x1:float = XS[i+1]-_width(XS[i+1])*0.5-5.5
			var z0:float = ZS[j]+_width(ZS[j])*0.5+5.5
			var z1:float = ZS[j+1]-_width(ZS[j+1])*0.5-5.5
			var p := Vector3((x0+x1)*0.5,0,(z0+z1)*0.5)
			var key := Vector2i(XS[i],ZS[j])
			if key in [Vector2i(-80,-190),Vector2i(0,-190),Vector2i(-420,105),Vector2i(-335,-275),Vector2i(250,-190),Vector2i(420,275)]:
				continue
			var style := _neighborhood(p)
			var width := x1-x0
			var depth := z1-z0
			if minf(width,depth)<15 or (i*3+j*5)%17==7:
				_park(p,width,depth)
				continue
			if style in [0,1,3,5]:
				_pavers.append(_pose(p-Vector3.UP*0.035,0,Vector3(width+5.8,1,depth+5.8)))
			var cols := 1 if style==1 else 2
			var rows := 1 if depth<37 or style==1 else 2
			for col in range(cols):
				for row in range(rows):
					var sx := width/cols
					var sz := depth/rows
					var w := minf(sx-3.5,40 if style==1 else (16 if style in [2,4] else 27))
					var d := minf(sz-3,34 if style==1 else (15 if style in [2,4] else 23))
					var x := x0+sx*(col+0.5)
					var z := z0+d/2 if row==0 else z1-d/2
					var floors := _rng.randi_range(2,4)
					match style:
						0: floors = _rng.randi_range(5,15)
						1: floors = 2
						2,4: floors = _rng.randi_range(1,3)
						3: floors = _rng.randi_range(3,6)
						5: floors = _rng.randi_range(4,8)
					var b := BuildingFactory.create_building(w,d,floors,style,generation_seed+i*1000+j*10+col*2+row,_facade)
					b.position = Vector3(x,0,z)
					if row==1:
						b.rotation.y = PI
					add_child(b)
					generated_building_count += 1
					_register_exclusion_rect(b.position,Vector2(w,d)*0.5+Vector2.ONE*1.8,"building")
					if style==1 and sz>d+10:
						for r in range(3):
							_add_parked_car(Vector3(x-6+4*r,-0.04,z1-4),0)
					if style==3 and col==0:
						var signboard := Label3D.new()
						signboard.text = ["NORI","ARCADE","MOTEL","LOTUS","KITE","SODA"][posmod(i+j+row,6)]
						signboard.font_size = 80
						signboard.pixel_size = 0.017
						signboard.position = Vector3(0,4.22,-d/2-0.23)
						signboard.rotation.y = PI
						signboard.visibility_range_end = 95
						b.add_child(signboard)

func _neighborhood(p:Vector3) -> int:
	var best := INF
	var style := 0
	for district in DISTRICTS:
		var dist := Vector2(p.x,p.z).distance_to(district.center)
		if dist<best:
			best = dist
			style = district.style
	return style

func _park(p:Vector3,w:float,d:float) -> void:
	_pavers.append(_pose(p-Vector3.UP*0.025,0,Vector3(w,1,2)))
	for s in [-1,1]:
		for t in [-1,1]:
			_trees.append(p+Vector3(s*w*0.33,0,t*d*0.32))
	if d>18:
		for s in [-1,1]:
			_add_box_prop(p+Vector3(s*3,0.27,1.6),Vector3(2.5,0.45,0.6),Color("b58355"),"ParkBench",true)

func _create_city_furniture() -> void:
	# Place the quay beyond the eastern perimeter road, with a navigable clear lane.
	_pavers.append(_pose(Vector3(505,-0.015,0),0,Vector3(12,1,830)))
	for z in range(-380,390,32):
		_lamp(Vector3(508,0,z),Vector3.LEFT)
	_add_box_prop(Vector3(512,-0.87,0),Vector3(2,2.6,900),Color("c9bca2"),"SeaWall",true)
	for z in [130,205,280,355]:
		_add_box_prop(Vector3(546,-0.6,z),Vector3(68,0.45,5),Color("947552"),"MarinaPontoon",true)
		for s in [-1,1]:
			var boat := Vector3(548+s*13,-0.87,z+s*7)
			_add_box_prop(boat,Vector3(16,1.8,5),Color("eee8d8"),"LaunchHull")
			_add_box_prop(boat+Vector3.UP*1.4,Vector3(8,1.3,4),Color("326375"),"LaunchCabin")
			_add_box_prop(boat+Vector3.UP*2.2,Vector3(9,0.34,4.5),PAINT,"SunDeck")
	for x in range(-550,551,85):
		var peak := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.radial_segments=9
		cone.bottom_radius=142
		cone.top_radius=_rng.randf_range(12,46)
		cone.height=_rng.randf_range(55,134)
		peak.mesh=cone
		peak.position=Vector3(x,cone.height/2-6,-724)
		peak.material_override=_make_material(Color("47655e"),0.96)
		add_child(peak)
	for i in range(220):
		_trees.append(Vector3(_rng.randf_range(-480,480),0,_rng.randf_range(-570,-440)))

func _create_landmarks() -> void:
	# Twin-arch office tower and skybridge: Central Heights.
	for side in [-1.0, 1.0]:
		var tower := BuildingFactory.create_building(22.0, 25.0, 18, 0, generation_seed + int(side * 17.0),_facade)
		tower.name = "MeridianCurtainWallTower"
		tower.position = Vector3(side * 24.0, 0, -140)
		add_child(tower)
		_register_exclusion_rect(tower.position,Vector2(13,15),"tower")
	_add_box_prop(Vector3(0, 46.0, -140.0), Vector3(58.0, 5.5, 8.0), Color("647f89"), "Skybridge", true)
	landmarks.append({"name": "Meridian Twin Arch", "position": Vector3(0, 0, -140)})

	# Rust-orange container gantry and three container rows: Old Harbor.
	_add_box_prop(Vector3(-403, 15, 140), Vector3(2.0, 30.0, 2.0), Color("d26f37"), "GantryLeg", true)
	_add_box_prop(Vector3(-374, 15, 140), Vector3(2.0, 30.0, 2.0), Color("d26f37"), "GantryLeg", true)
	_add_box_prop(Vector3(-388.5, 30, 140), Vector3(31.0, 2.5, 2.4), Color("df7837"), "GantryBeam", true)
	_add_box_prop(Vector3(-388.5, 22, 140), Vector3(12.0, 0.65, 0.65), Color("d99a4e"), "CraneTrolley", true)
	for row in range(3):
		for column in range(4):
			var container_color: Color = [Color("b6533c"), Color("3f7281"), Color("c38b3b"), Color("65766e")][_rng.randi_range(0, 3)]
			_add_box_prop(Vector3(-403 + float(column)*15,1.3,120+float(row)*19), Vector3(12.5, 2.8, 3.4), container_color, "FreightContainer", true)
	landmarks.append({"name": "Old Harbor Crane", "position": Vector3(-353, 0, 135)})

	# Hilltop water tower: Westbrook.
	_cylinder_prop(Vector3(-302, 8.0, -236), 0.75, 16.0, Color("777e79"), "WaterTowerLeg")
	_cylinder_prop(Vector3(-302, 17.5, -236), 8.0, 4.2, Color("69838a"), "WaterTowerTank")
	_add_box_prop(Vector3(-302, 20.0, -236), Vector3(17.0, 0.6, 0.55), Color("d4d8c8"), "WaterTowerName")
	landmarks.append({"name": "Westbrook Water Tower", "position": Vector3(-302, 0, -236)})

	# Circular shopping hall: Neon Market.
	_cylinder_prop(Vector3(292, 4.2, -153), 26.0, 8.0, Color("625f68"), "AsterArcade")
	_cylinder_prop(Vector3(292, 8.5, -153), 24.0, 1.0, Color("38c8b5"), "ArcadeRoofRing")
	for index in range(12):
		var angle := TAU * float(index) / 12.0
		var position := Vector3(292 + cos(angle) * 27.0, 15.0, -153 + sin(angle) * 27.0)
		_add_box_prop(position, Vector3(1.6, 22.0, 2.0), Color("ff9c5e") if index % 2 == 0 else Color("38c8b5"), "ArcadeLightBlade")
	landmarks.append({"name": "Neon Market Arcade", "position": Vector3(292, 0, -153)})

	for x in [21,47]:
		for z in [-472,-454]:
			_cylinder_prop(Vector3(x,4,z),0.85,8.3,Color("626464"),"LookoutPier")
	# North Ridge lookout, radio mast and switchback viewpoint.
	_add_box_prop(Vector3(34, 8, -463), Vector3(34, 1.3, 24), Color("87918b"), "RidgeLookout", true)
	_cylinder_prop(Vector3(28, 22, -463), 0.55, 26.0, Color("a5a59b"), "RadioMast")
	landmarks.append({"name": "North Ridge Lookout", "position": Vector3(28, 0, -463)})

	# Coastal lighthouse, boardwalk and marina pontoons.
	_cylinder_prop(Vector3(436, 10.0, 318), 4.4, 20.0, Color("e3e1d4"), "AsterLighthouse")
	_cylinder_prop(Vector3(436, 20.0, 318), 4.0, 2.3, Color("38c8b5"), "LighthouseCap")
	_add_box_prop(Vector3(436, 16.5, 313.5), Vector3(8.9, 1.3, 0.16), Color("79d5d0"), "LighthouseWindow")
	landmarks.append({"name": "Sunset Point Lighthouse", "position": Vector3(436, 0, 318)})

func _spaced(p:Vector3) -> bool:
	for existing in vegetation_positions:
		if existing.distance_squared_to(p)<12.25:
			return false
	return true

func _create_vegetation() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.26
	trunk_mesh.height = 2.8
	trunk_mesh.radial_segments = 7
	var trunk_multimesh := MultiMesh.new()
	trunk_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	trunk_multimesh.mesh = trunk_mesh
	var foliage_mesh := SphereMesh.new()
	foliage_mesh.radius = 1.6
	foliage_mesh.height = 3.5
	foliage_mesh.radial_segments = 7
	foliage_mesh.rings = 4
	var foliage_multimesh := MultiMesh.new()
	foliage_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	foliage_multimesh.mesh = foliage_mesh
	_register_exclusion_circle(Vector3.ZERO, 8.0, "vehicle_spawn")
	_build_placement_spatial_index()
	vegetation_positions.clear()
	vegetation_scales.clear()
	for p in _trees:
		if is_tree_position_clear(p) and _spaced(p):
			vegetation_positions.append(p)
			vegetation_scales.append(_rng.randf_range(0.91,1.42))
	for x in range(-500, 501, 30):
		for z in range(-460, 440, 34):
			var position := Vector3(
				float(x) + _rng.randf_range(-8, 8),
				0.0,
				float(z) + _rng.randf_range(-8, 8)
			)
			if _rng.randf() < 0.26 and is_tree_position_clear(position) and _spaced(position):
				vegetation_positions.append(position)
				vegetation_scales.append(_rng.randf_range(0.78, 1.28))
	trunk_multimesh.instance_count = vegetation_positions.size()
	foliage_multimesh.use_colors = true
	foliage_multimesh.instance_count = vegetation_positions.size()
	for tree_index in range(vegetation_positions.size()):
		var position: Vector3 = vegetation_positions[tree_index]
		var scale_value: float = vegetation_scales[tree_index]
		var tree_transform := Transform3D(Basis.IDENTITY.scaled(Vector3(scale_value, scale_value, scale_value)), position + Vector3.UP * 1.4 * scale_value)
		trunk_multimesh.set_instance_transform(tree_index, tree_transform)
		foliage_multimesh.set_instance_color(tree_index,[Color("5e864e"),Color("376b54"),Color("789554"),Color("496f46")][tree_index%4])
		foliage_multimesh.set_instance_transform(tree_index, Transform3D(Basis.IDENTITY.scaled(Vector3(scale_value, scale_value, scale_value)), position + Vector3.UP * 4.0 * scale_value))
		_add_chunked_cylinder_collision(position + Vector3.UP * 1.4 * scale_value, TREE_TRUNK_RADIUS * scale_value, 2.8 * scale_value, true)
	var trunks := MultiMeshInstance3D.new()
	trunks.name = "InstancedStreetTreeTrunks"
	trunks.multimesh = trunk_multimesh
	trunks.material_override = _make_material(Color("635341"), 0.94)
	trunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trunks)
	var foliage := MultiMeshInstance3D.new()
	foliage.name = "InstancedStreetTreeCanopies"
	foliage.multimesh = foliage_multimesh
	var leaves := _make_material(Color.WHITE, 0.95)
	leaves.vertex_color_use_as_albedo = true
	foliage.material_override = leaves
	foliage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foliage)

func _build_placement_spatial_index() -> void:
	_placement_cells.clear()
	for segment in road_segments:
		var start: Vector3 = segment["start"]
		var finish: Vector3 = segment["end"]
		var clearance := float(segment["width"]) * 0.5 + ROAD_SHOULDER_WIDTH + SIDEWALK_WIDTH + TREE_TRUNK_RADIUS + TREE_SAFETY_MARGIN
		var bounds := Rect2(
			Vector2(minf(start.x, finish.x), minf(start.z, finish.z)) - Vector2.ONE * clearance,
			Vector2(absf(finish.x - start.x), absf(finish.z - start.z)) + Vector2.ONE * clearance * 2.0
		)
		_placement_zones.append({
			"kind": "segment",
			"start": start,
			"end": finish,
			"clearance": clearance,
			"bounds": bounds,
		})
	for zone_index in range(_placement_zones.size()):
		var zone: Dictionary = _placement_zones[zone_index]
		var bounds: Rect2 = zone["bounds"]
		var minimum_cell := Vector2i(
			floori(bounds.position.x / PLACEMENT_CELL_SIZE),
			floori(bounds.position.y / PLACEMENT_CELL_SIZE)
		)
		var maximum_cell := Vector2i(
			floori((bounds.position.x + bounds.size.x) / PLACEMENT_CELL_SIZE),
			floori((bounds.position.y + bounds.size.y) / PLACEMENT_CELL_SIZE)
		)
		for cell_x in range(minimum_cell.x, maximum_cell.x + 1):
			for cell_z in range(minimum_cell.y, maximum_cell.y + 1):
				var cell := Vector2i(cell_x, cell_z)
				var zone_indices: Array = _placement_cells.get(cell, [])
				zone_indices.append(zone_index)
				_placement_cells[cell] = zone_indices

func is_tree_position_clear(position: Vector3) -> bool:
	var cell := Vector2i(
		floori(position.x / PLACEMENT_CELL_SIZE),
		floori(position.z / PLACEMENT_CELL_SIZE)
	)
	var zone_indices: Array = _placement_cells.get(cell, [])
	for zone_index in zone_indices:
		var zone: Dictionary = _placement_zones[zone_index]
		match String(zone["kind"]):
			"segment":
				var start: Vector3 = zone["start"]
				var finish: Vector3 = zone["end"]
				var segment := finish - start
				var closest_t := clampf((position - start).dot(segment) / maxf(segment.length_squared(), 0.0001), 0.0, 1.0)
				if position.distance_to(start + segment * closest_t) < float(zone["clearance"]):
					return false
			"circle":
				var center: Vector3 = zone["center"]
				if Vector2(position.x, position.z).distance_to(Vector2(center.x, center.z)) < float(zone["radius"]):
					return false
			"rect":
				var center: Vector3 = zone["center"]
				var half_extents: Vector2 = zone["half_extents"]
				if absf(position.x - center.x) < half_extents.x and absf(position.z - center.z) < half_extents.y:
					return false
	return true

func get_tree_placement_violations() -> Array[Vector3]:
	var violations: Array[Vector3] = []
	for position in vegetation_positions:
		if not is_tree_position_clear(position):
			violations.append(position)
	return violations

func set_debug_visualization(enabled: bool) -> void:
	if enabled and not is_instance_valid(_debug_geometry):
		var line_material := StandardMaterial3D.new()
		line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		line_material.vertex_color_use_as_albedo = true
		var line_mesh := ImmediateMesh.new()
		line_mesh.surface_begin(Mesh.PRIMITIVE_LINES, line_material)
		for segment in road_segments:
			var start: Vector3 = segment["start"] + Vector3.UP * 0.12
			var finish: Vector3 = segment["end"] + Vector3.UP * 0.12
			var direction := Vector3(finish.x - start.x, 0.0, finish.z - start.z).normalized()
			var lateral := Vector3(-direction.z, 0.0, direction.x)
			var road_half_width := float(segment["width"]) * 0.5
			for clearance_value in [0.0, ROAD_SHOULDER_WIDTH + SIDEWALK_WIDTH + TREE_TRUNK_RADIUS + TREE_SAFETY_MARGIN]:
				var half_width: float = road_half_width + float(clearance_value)
				var color: Color = Color("ffcc55") if is_zero_approx(float(clearance_value)) else Color("ff5533")
				var left_start: Vector3 = start + lateral * half_width
				var right_start: Vector3 = start - lateral * half_width
				var left_finish: Vector3 = finish + lateral * half_width
				var right_finish: Vector3 = finish - lateral * half_width
				_add_debug_line(line_mesh, left_start, left_finish, color)
				_add_debug_line(line_mesh, right_start, right_finish, color)
				_add_debug_line(line_mesh, left_start, right_start, color)
				_add_debug_line(line_mesh, left_finish, right_finish, color)
		for index in range(vegetation_positions.size()):
			var tree_base: Vector3 = vegetation_positions[index]
			var tree_height := 2.8 * vegetation_scales[index]
			var tree_radius := TREE_TRUNK_RADIUS * vegetation_scales[index]
			for side in range(8):
				var first_angle := TAU * float(side) / 8.0
				var second_angle := TAU * float(side + 1) / 8.0
				var first_offset := Vector3(cos(first_angle) * tree_radius, 0.0, sin(first_angle) * tree_radius)
				var second_offset := Vector3(cos(second_angle) * tree_radius, 0.0, sin(second_angle) * tree_radius)
				_add_debug_line(line_mesh, tree_base + first_offset, tree_base + second_offset, Color("49e6ab"))
				_add_debug_line(
					line_mesh,
					tree_base + Vector3.UP * tree_height + first_offset,
					tree_base + Vector3.UP * tree_height + second_offset,
					Color("49e6ab")
				)
				if side % 2 == 0:
					_add_debug_line(
						line_mesh,
						tree_base + first_offset,
						tree_base + Vector3.UP * tree_height + first_offset,
						Color("49e6ab")
					)
		line_mesh.surface_end()
		_debug_geometry = MeshInstance3D.new()
		_debug_geometry.name = "RoadAndTreeDebugGeometry"
		_debug_geometry.mesh = line_mesh
		_debug_geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_debug_geometry)
	if is_instance_valid(_debug_geometry):
		_debug_geometry.visible = enabled

func _add_debug_line(mesh: ImmediateMesh, start: Vector3, finish: Vector3, color: Color) -> void:
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(start)
	mesh.surface_add_vertex(finish)

func _position_clear_of_roads(position: Vector3, extra_clearance: float) -> bool:
	for segment in road_segments:
		var start: Vector3 = segment["start"]
		var finish: Vector3 = segment["end"]
		var line := finish - start
		var closest_t := clampf((position - start).dot(line) / maxf(line.length_squared(), 0.0001), 0.0, 1.0)
		var clearance := float(segment["width"]) * 0.5 + extra_clearance
		if position.distance_to(start + line * closest_t) < clearance:
			return false
	return true

func _register_exclusion_circle(center: Vector3, radius: float, source: String) -> void:
	var expanded_radius := radius + TREE_TRUNK_RADIUS + TREE_SAFETY_MARGIN
	_placement_zones.append({
		"kind": "circle",
		"center": center,
		"radius": expanded_radius,
		"source": source,
		"bounds": Rect2(Vector2(center.x, center.z) - Vector2.ONE * expanded_radius, Vector2.ONE * expanded_radius * 2.0),
	})

func _register_exclusion_rect(center: Vector3, half_extents: Vector2, source: String) -> void:
	_placement_zones.append({
		"kind": "rect",
		"center": center,
		"half_extents": half_extents,
		"source": source,
		"bounds": Rect2(Vector2(center.x, center.z) - half_extents, half_extents * 2.0),
	})

func _get_collision_chunk(position: Vector3) -> StaticBody3D:
	var chunk_key := Vector2i(
		floori(position.x / COLLISION_CHUNK_SIZE),
		floori(position.z / COLLISION_CHUNK_SIZE)
	)
	var chunk := _placement_collision_chunks.get(chunk_key) as StaticBody3D
	if chunk == null:
		chunk = StaticBody3D.new()
		chunk.name = "StaticCollisionChunk_%d_%d" % [chunk_key.x, chunk_key.y]
		chunk.position = Vector3(chunk_key.x * COLLISION_CHUNK_SIZE, 0.0, chunk_key.y * COLLISION_CHUNK_SIZE)
		chunk.collision_layer = 1
		chunk.collision_mask = 1
		add_child(chunk)
		_placement_collision_chunks[chunk_key] = chunk
	return chunk

func _add_chunked_cylinder_collision(position: Vector3, radius: float, height: float, is_tree: bool) -> void:
	var chunk := _get_collision_chunk(position)
	var collision := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	collision.shape = cylinder
	collision.position = position - chunk.position
	chunk.add_child(collision)
	if is_tree:
		active_tree_collision_count += 1
		var chunk_key := Vector2i(
			floori(position.x / COLLISION_CHUNK_SIZE),
			floori(position.z / COLLISION_CHUNK_SIZE)
		)
		var tree_shapes: Array = _tree_collision_chunks.get(chunk_key, [])
		tree_shapes.append(collision)
		_tree_collision_chunks[chunk_key] = tree_shapes

func get_tree_collision_chunk_keys() -> Array[Vector2i]:
	var keys: Array[Vector2i] = []
	for key in _tree_collision_chunks:
		keys.append(key)
	return keys

func set_tree_collision_chunk_active(chunk_key: Vector2i, active: bool) -> bool:
	if not _tree_collision_chunks.has(chunk_key):
		return false
	var tree_shapes: Array = _tree_collision_chunks[chunk_key]
	var currently_active := not bool(tree_shapes[0].disabled)
	if currently_active == active:
		return true
	for shape in tree_shapes:
		(shape as CollisionShape3D).set_deferred("disabled", not active)
	active_tree_collision_count += tree_shapes.size() if active else -tree_shapes.size()
	return true

func _add_chunked_box_collision(position: Vector3, size: Vector3, is_tree: bool) -> void:
	var chunk := _get_collision_chunk(position)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	collision.position = position - chunk.position
	chunk.add_child(collision)
	if is_tree:
		active_tree_collision_count += 1

func _add_parked_car(position: Vector3, yaw: float) -> void:
	if not _position_clear_of_roads(position, 2.5):
		return
	_register_exclusion_circle(position, 2.6, "parked_vehicle")
	var car := StaticBody3D.new()
	car.name = "ParkedPortAsterVehicle"
	car.position = position
	car.rotation.y = yaw
	add_child(car)
	var car_collision := CollisionShape3D.new()
	var car_box := BoxShape3D.new()
	car_box.size = Vector3(1.8, 1.35, 3.9)
	car_collision.shape = car_box
	car_collision.position.y = 0.72
	car.add_child(car_collision)
	var colors := [Color("a9433d"), Color("427587"), Color("c5b99c"), Color("41484c"), Color("8c9a7e")]
	var shell := _add_box_prop(Vector3.ZERO, Vector3(1.7, 0.56, 3.8), colors[_rng.randi_range(0, colors.size() - 1)], "ParkedBody")
	shell.reparent(car)
	shell.position = Vector3(0, 0.57, 0)
	var cabin := _add_box_prop(Vector3(0, 0.98, 0.12), Vector3(1.35, 0.53, 1.75), Color("21363d"), "ParkedGlassCabin")
	cabin.reparent(car)
	cabin.position = Vector3(0, 0.98, 0.12)
	for side in [-1.0, 1.0]:
		for z in [-1.22, 1.22]:
			var tire := _cylinder_prop(Vector3(side * 0.83, 0.34, z), 0.32, 0.19, Color("171b1c"), "ParkedTire")
			tire.reparent(car)
			tire.position = Vector3(side * 0.83, 0.34, z)
			tire.rotation.z = PI * 0.5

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
	_sun.light_energy = lerpf(0.055, 1.15, daylight)
	_sun.light_color = Color("ffc483").lerp(Color("fff1d2"), daylight)
	_sun.rotation_degrees = Vector3(-lerpf(-12.0, 55.0, daylight), -28, 0)
	var sky_material := _environment.sky.sky_material as ProceduralSkyMaterial
	if sky_material != null:
		sky_material.sky_top_color = Color("172839").lerp(Color("3e82bd"), daylight)
		sky_material.sky_horizon_color = Color("745064").lerp(Color("e4c4a0"), daylight).lerp(Color("f19a62"), twilight * 0.55)
		_environment.sky.sky_material = sky_material
	_environment.ambient_light_energy = lerpf(0.20, 0.73, daylight)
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

func _add_box_prop(position: Vector3, size: Vector3, color: Color, label: String, solid: bool = false) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = label
	mesh_instance.position = position
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _make_material(color, 0.72)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	if not label.begins_with("Parked") and size.x >= 1.0 and size.z >= 1.0:
		_register_exclusion_rect(
			position,
			Vector2(size.x * 0.5 + TREE_TRUNK_RADIUS + TREE_SAFETY_MARGIN, size.z * 0.5 + TREE_TRUNK_RADIUS + TREE_SAFETY_MARGIN),
			"prop"
		)
	if solid:
		_add_chunked_box_collision(position, size, false)
	return mesh_instance

func _cylinder_prop(position: Vector3, radius: float, height: float, color: Color, label: String) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = label
	mesh_instance.position = position
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _make_material(color, 0.68)
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
	if radius >= 0.5:
		_register_exclusion_circle(position, radius, "cylinder_prop")
		_add_chunked_cylinder_collision(position, radius, height, false)
	return mesh_instance

func _make_material(color: Color, roughness: float, emissive: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emissive:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.8
	return material

func _add_quad(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point in [a, b, c, a, c, d]:
		builder.set_normal(Vector3.UP)
		builder.add_vertex(point)

