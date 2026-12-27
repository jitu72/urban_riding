extends Node3D
class_name WorldGenerator

signal conditions_changed(time_hours: float, weather: String)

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

var road_graph: Array[PackedVector3Array] = []
var road_segments: Array[Dictionary] = []
var landmarks: Array[Dictionary] = []
var generation_seed := CITY_SEED
var vegetation_positions: Array[Vector3] = []
var vegetation_scales: Array[float] = []
var active_tree_collision_count := 0
var time_of_day := 16.4
var cycle_enabled := true
var cycle_speed := 1.0
var weather := "CLEAR"
var follow_target: Node3D
var _rng := RandomNumberGenerator.new()
var _environment: Environment
var _sun: DirectionalLight3D
var _rain: GPUParticles3D
var _lane_transforms: Array[Transform3D] = []
var _center_transforms: Array[Transform3D] = []
var _edge_transforms: Array[Transform3D] = []
var _road_transforms: Array[Transform3D] = []
var _sidewalk_transforms: Array[Transform3D] = []
var _curb_transforms: Array[Transform3D] = []
var _sign_pole_transforms: Array[Transform3D] = []
var _sign_panel_transforms: Array[Transform3D] = []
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
	return closest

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
	var plane_shape := WorldBoundaryShape3D.new()
	shape.shape = plane_shape
	shape.position.y = -0.10
	terrain.add_child(shape)
	add_child(terrain)
	var ground := MeshInstance3D.new()
	ground.name = "PortAsterGround"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1500, 1400)
	plane.subdivide_width = 100
	plane.subdivide_depth = 95
	ground.mesh = plane
	ground.position.y = -0.12
	var ground_material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	render_mode cull_back;
	void fragment() {
		vec2 cell = floor(UV * vec2(130.0, 120.0));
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
	water.size = Vector2(520, 1160)
	ocean.mesh = water
	ocean.position = Vector3(770, -1.7, 20)
	var water_material := ShaderMaterial.new()
	var water_shader := Shader.new()
	water_shader.code = """
	shader_type spatial;
	render_mode cull_disabled;
	uniform float wave_scale = 0.065;
	void fragment() {
		vec2 p = UV * 38.0;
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

func _create_road_network() -> void:
	_add_road(Vector3(-560, 0, 0), Vector3(560, 0, 0), 22.0, "Aster Boulevard")
	_add_road(Vector3(0, 0, -535), Vector3(0, 0, 520), 20.0, "Civic Avenue")
	_add_road(Vector3(-470, 0, -430), Vector3(470, 0, -430), 14.0, "North Loop")
	_add_road(Vector3(-500, 0, 390), Vector3(495, 0, 390), 15.0, "Coast Highway")
	_add_road(Vector3(-470, 0, -430), Vector3(-500, 0, 390), 14.0, "West Loop")
	_add_road(Vector3(470, 0, -430), Vector3(495, 0, 390), 14.0, "Harbor Loop")

	for x in [-420.0, -335.0, -250.0, -165.0, -80.0, 80.0, 165.0, 250.0, 335.0, 420.0]:
		_add_road(Vector3(x, 0, -420), Vector3(x, 0, 385), 11.5, "District Street")
	for z in [-360.0, -275.0, -190.0, -105.0, 105.0, 190.0, 275.0, 350.0]:
		_add_road(Vector3(-490, 0, z), Vector3(490, 0, z), 11.5, "District Street")

	_add_road(Vector3(-230, 0, 390), Vector3(-310, 0, 480), 8.0, "Harbor Access")
	_add_road(Vector3(260, 0, 390), Vector3(350, 0, 475), 8.0, "Marina Access")
	_add_road(Vector3(-20, 0, -275), Vector3(-90, 0, -340), 8.0, "Ridge Road")
	_add_road(Vector3(-90, 0, -340), Vector3(-45, 0, -415), 8.0, "Ridge Road")
	_add_road(Vector3(-45, 0, -415), Vector3(45, 0, -470), 8.0, "Ridge Road")
	_add_road(Vector3(45, 0, -470), Vector3(170, 0, -440), 8.0, "Ridge Road")
	_add_road(Vector3(170, 0, -440), Vector3(215, 0, -350), 8.0, "Ridge Road")

	_add_roundabout(Vector3(-325, 0, -70))
	_add_roundabout(Vector3(320, 0, 40))
	_add_roundabout(Vector3(285, 0, 330))

	# The elevated Port Aster Link rises over an arterial and descends into the harbor.
	_add_road_route(
		[
			Vector3(-110, 0, 190), Vector3(-80, 2.0, 220),
			Vector3(-42, 6.0, 250), Vector3(120, 6.0, 250),
			Vector3(178, 7.0, 250), Vector3(240, 12.0, 255),
			Vector3(365, 12.0, 255), Vector3(435, 3.0, 275),
		],
		12.0,
		"Port Aster Link"
	)
	_add_bridge_supports(Vector3(180, 0, 250), 180.0, 9.0)

	# A shallow cut-and-cover tunnel below the north approach remains part of the same road graph.
	_add_road_route(
		[
			Vector3(-165, 0, -190), Vector3(-165, -1.8, -220),
			Vector3(-165, -2.0, -310), Vector3(-130, 0, -345),
		],
		11.5,
		"North Ridge Tunnel"
	)
	_add_tunnel_portal(Vector3(-165, -1.0, -218), 0.0)
	_add_tunnel_portal(Vector3(-142, -1.0, -332), 0.72)
	_add_downtown_crosswalks()

func _add_road(start: Vector3, finish: Vector3, width: float, road_name: String) -> void:
	if start.distance_to(finish) < 1.0:
		return
	var midpoint := (start + finish) * 0.5
	var direction := (finish - start).normalized()
	var horizontal_length := Vector2(direction.x, direction.z).length() * start.distance_to(finish)
	var yaw := atan2(direction.x, direction.z)
	var pitch := -atan2(finish.y - start.y, horizontal_length)
	_create_road_visual(start, finish, width, yaw, pitch, road_name)
	_create_road_collision(midpoint, width, start.distance_to(finish), yaw, pitch, road_name)
	var route := PackedVector3Array([start, finish])
	road_graph.append(route)
	road_segments.append({
		"start": start,
		"end": finish,
		"width": width,
		"name": road_name,
	})

func _add_road_route(points: Array[Vector3], width: float, road_name: String) -> void:
	for index in range(points.size() - 1):
		_add_road(points[index], points[index + 1], width, road_name)

func _create_road_materials() -> void:
	_asphalt_material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
	shader_type spatial;
	void fragment() {
		vec2 grain_uv = UV * vec2(155.0, 3600.0);
		float grain = fract(sin(dot(floor(grain_uv), vec2(127.1, 311.7))) * 43758.5453);
		float variation = (grain - 0.5) * 0.018;
		float patch = smoothstep(0.82, 0.91, fract(sin(dot(floor(UV * vec2(18.0, 48.0)), vec2(41.7, 289.1))) * 15731.7));
		ALBEDO = vec3(0.17, 0.18, 0.19) + variation - patch * 0.004;
		ROUGHNESS = 0.94;
	}
	"""
	_asphalt_material.shader = shader
	_sidewalk_material = _make_material(Color("777c79"), 0.91)

func _create_road_visual(start: Vector3, finish: Vector3, width: float, yaw: float, pitch: float, label: String) -> void:
	var midpoint := (start + finish) * 0.5
	var direction := (finish - start).normalized()
	var length := start.distance_to(finish)
	var rotation_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var side := rotation_basis.x
	var road_scale := Basis.IDENTITY.scaled(Vector3(width, 1.0, length + 0.3))
	_road_transforms.append(Transform3D(rotation_basis * road_scale, midpoint + Vector3.UP * 0.04))
	var spacing := 10.0
	var center_offset := 0.12 if width >= 14.0 else 0.0
	var dash_count := int(length / spacing)
	for dash in range(1, dash_count):
		var distance := float(dash) * spacing
		var amount := distance / length
		var dash_center := start.lerp(finish, amount) + Vector3.UP * 0.105
		for sign_value in [-1.0, 1.0]:
			var edge_position: Vector3 = dash_center + side * float(sign_value) * (width * 0.5 - 0.34)
			_edge_transforms.append(Transform3D(rotation_basis, edge_position))
		if int(dash) % 2 == 0:
			if center_offset > 0.0:
				_center_transforms.append(Transform3D(rotation_basis, dash_center + side * center_offset))
				_center_transforms.append(Transform3D(rotation_basis, dash_center - side * center_offset))
			else:
				_lane_transforms.append(Transform3D(rotation_basis, dash_center))

	if width >= 9.0 and width <= 22.0:
		for sign_value in [-1.0, 1.0]:
			var sidewalk_position := midpoint + side * float(sign_value) * (width * 0.5 + 1.28) + Vector3.UP * 0.025
			var sidewalk_scale := Basis.IDENTITY.scaled(Vector3(1.7, 1.0, length + 0.4))
			_sidewalk_transforms.append(Transform3D(rotation_basis * sidewalk_scale, sidewalk_position))
			var sidewalk_body := StaticBody3D.new()
			sidewalk_body.name = "SidewalkCollision"
			sidewalk_body.position = sidewalk_position + Vector3.DOWN * 0.075
			sidewalk_body.rotation = Vector3(pitch, yaw, 0.0)
			var sidewalk_collision := CollisionShape3D.new()
			var sidewalk_shape := BoxShape3D.new()
			sidewalk_shape.size = Vector3(1.7, 0.15, length + 0.4)
			sidewalk_collision.shape = sidewalk_shape
			sidewalk_body.add_child(sidewalk_collision)
			add_child(sidewalk_body)
			var curb_position := midpoint + side * float(sign_value) * (width * 0.5 + 0.30) + Vector3.UP * 0.085
			var curb_scale := Basis.IDENTITY.scaled(Vector3(0.24, 0.15, length + 0.2))
			_curb_transforms.append(Transform3D(rotation_basis * curb_scale, curb_position))
	_road_count += 1

func _create_road_collision(center: Vector3, width: float, length: float, yaw: float, pitch: float, label: String) -> void:
	var road := StaticBody3D.new()
	road.name = "Road_" + label.replace(" ", "")
	road.position = center
	road.position.y -= 0.07
	road.rotation = Vector3(pitch, yaw, 0)
	road.set_meta("surface", "asphalt")
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.18, maxf(0.2, length))
	collision.shape = box
	road.add_child(collision)
	add_child(road)

func _add_roundabout(center: Vector3) -> void:
	_register_exclusion_circle(
		center,
		25.0,
		"roundabout"
	)
	var ring := MeshInstance3D.new()
	ring.name = "RoundaboutApron"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 25.0
	mesh.bottom_radius = 25.0
	mesh.height = 0.08
	mesh.radial_segments = 48
	ring.mesh = mesh
	ring.position = center + Vector3.UP * 0.015
	ring.material_override = _make_material(ASPHALT, 0.91)
	add_child(ring)
	var body := StaticBody3D.new()
	body.position = center + Vector3.DOWN * 0.04
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 25.0
	cylinder.height = 0.18
	shape.shape = cylinder
	body.add_child(shape)
	add_child(body)
	var island := MeshInstance3D.new()
	var island_mesh := CylinderMesh.new()
	island_mesh.top_radius = 6.5
	island_mesh.bottom_radius = 6.5
	island_mesh.height = 0.58
	island.mesh = island_mesh
	island.position = center + Vector3.UP * 0.29
	island.material_override = _make_material(Color("627454"), 0.96)
	add_child(island)
	var island_body := StaticBody3D.new()
	island_body.position = island.position
	var island_collision := CollisionShape3D.new()
	var island_shape := CylinderShape3D.new()
	island_shape.radius = 6.5
	island_shape.height = 0.58
	island_collision.shape = island_shape
	island_body.add_child(island_collision)
	add_child(island_body)
	_add_box_prop(center + Vector3(0, 0.88, 0), Vector3(0.45, 1.25, 0.45), Color("8c9d88"), "Roundabout sculpture", true)

func _add_bridge_supports(center: Vector3, length: float, height: float) -> void:
	for index in range(9):
		var x := center.x - length * 0.5 + float(index) * length / 8.0
		if absf(x - center.x) < 15.0:
			continue
		var pier_position := Vector3(x, height * 0.5 - 0.25, center.z)
		if _position_clear_of_roads(pier_position, 1.3):
			_add_box_prop(pier_position, Vector3(1.8, height, 2.2), Color("707a7b"), "ViaductPier", true)
	_add_box_prop(center + Vector3(0, height - 0.15, 0), Vector3(length + 4.0, 0.42, 13.5), Color("858e8e"), "HarborBridgeDeck")

func _add_downtown_crosswalks() -> void:
	var paint := _make_material(Color("e6e1d2"), 0.73)
	for direction in [-1.0, 1.0]:
		for stripe in range(9):
			var x := -9.0 + float(stripe) * 2.25
			_add_box_prop(Vector3(x, 0.068, direction * 14.8), Vector3(1.35, 0.026, 0.58), Color("e6e1d2"), "CentralCrosswalkStripe").material_override = paint
			var z := -9.0 + float(stripe) * 2.25
			_add_box_prop(Vector3(direction * 14.8, 0.068, z), Vector3(0.58, 0.026, 1.35), Color("e6e1d2"), "CentralCrosswalkStripe").material_override = paint

func _add_tunnel_portal(position: Vector3, rotation_y: float) -> void:
	var portal := Node3D.new()
	portal.name = "RidgeTunnelPortal"
	portal.position = position
	portal.rotation.y = rotation_y
	add_child(portal)
	for side in [-1.0, 1.0]:
		_add_box_prop(position + Vector3(side * 7.0, 2.7, 0), Vector3(2.0, 6.0, 2.0), Color("777875"), "TunnelRetainingWall", true)
	_add_box_prop(position + Vector3(0, 5.6, 0), Vector3(16.0, 1.8, 2.0), Color("777875"), "TunnelLintel", true)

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
	_add_marking_multimesh("LaneEdgeMarkings", _edge_transforms, Vector3(0.10, 0.025, 3.0), _make_material(Color("e0ddc8"), 0.68))
	_add_marking_multimesh("LaneCenterMarkings", _lane_transforms, Vector3(0.13, 0.025, 4.0), _make_material(Color("e0ddc8"), 0.68))
	_add_marking_multimesh("BoulevardCenterLines", _center_transforms, Vector3(0.13, 0.027, 4.0), _make_material(Color("e5bd69"), 0.66))
	_add_visual_multimesh("StreetSignPosts", _unit_box_mesh(), _make_material(Color("687273"), 0.72), _sign_pole_transforms)
	_add_visual_multimesh("StreetNamePanels", _unit_box_mesh(), _make_material(Color("28796f"), 0.56), _sign_panel_transforms)
	_add_visual_multimesh("StreetLightPoles", _unit_cylinder_mesh(), _make_material(Color("566165"), 0.62), _streetlight_pole_transforms)
	_add_visual_multimesh("StreetLightArms", _unit_box_mesh(), _make_material(Color("596569"), 0.62), _streetlight_arm_transforms)
	_add_visual_multimesh("StreetLightLamps", _unit_box_mesh(), _make_material(Color("e5d8a4"), 0.36, true), _streetlight_lamp_transforms)
	var road_graph_node := Node3D.new()
	road_graph_node.name = "ConnectedAsphaltNetwork"
	road_graph_node.set_meta("segment_count", _road_count)
	add_child(road_graph_node)

func _add_marking_multimesh(label: String, transforms: Array[Transform3D], dimensions: Vector3, material: Material) -> void:
	if transforms.is_empty():
		return
	var marking_mesh := BoxMesh.new()
	marking_mesh.size = dimensions
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = marking_mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func _add_visual_multimesh(label: String, mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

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
	for district_index in range(DISTRICTS.size()):
		var district: Dictionary = DISTRICTS[district_index]
		_build_district(district, district_index)
		var title := Label3D.new()
		title.name = "DistrictMarker"
		title.text = String(district["name"])
		title.font_size = 56
		title.outline_size = 8
		title.pixel_size = 0.006
		title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		title.modulate = Color("d8efe8")
		title.outline_modulate = Color("162126")
		var center: Vector2 = district["center"]
		title.position = Vector3(center.x, 33, center.y)
		add_child(title)

func _build_district(district: Dictionary, district_index: int) -> void:
	var center: Vector2 = district["center"]
	var radius: float = district["radius"]
	var spacing := 36.0 if district_index == 0 else 31.0
	var count := 6 if district_index == 0 else 4
	for row in range(count):
		for column in range(count):
			var x := center.x + (float(column) - float(count - 1) * 0.5) * spacing
			var z := center.y + (float(row) - float(count - 1) * 0.5) * spacing
			var offset := Vector2(x, z).distance_to(center)
			if offset > radius:
				continue
			if district_index == 0 and absf(x) < 35.0 and absf(z) < 35.0:
				continue
			var width := _rng.randf_range(18.0, 29.0) if district_index != 0 else _rng.randf_range(23.0, 35.0)
			var depth := _rng.randf_range(17.0, 27.0)
			if _inside_road_corridor(x, z) or _building_overlaps_road(x, z, width, depth):
				continue
			var floors := 2 + _rng.randi_range(0, 2)
			if district_index == 0:
				floors = _rng.randi_range(5, 13)
			elif district_index == 3:
				floors = _rng.randi_range(3, 7)
			elif district_index == 4:
				floors = _rng.randi_range(1, 3)
			var building := BuildingFactory.create_building(width, depth, floors, int(district["style"]), generation_seed + district_index * 1000 + row * 37 + column)
			building.position = Vector3(x, 0, z)
			_register_exclusion_rect(
				building.position,
				Vector2(width * 0.5 + TREE_TRUNK_RADIUS + TREE_SAFETY_MARGIN, depth * 0.5 + TREE_TRUNK_RADIUS + TREE_SAFETY_MARGIN),
				"building"
			)
			if district_index == 1:
				building.name = "HarborWarehouse"
			elif district_index == 2:
				building.name = "WestbrookResidence"
			add_child(building)
			if district_index != 0 and _rng.randf() < 0.34:
				_add_parked_car(Vector3(x + width * 0.72, 0.17, z + depth * 0.22), _rng.randf_range(-0.2, 0.2))

func _inside_road_corridor(x: float, z: float) -> bool:
	if absf(x) < 17.0 or absf(z) < 17.0:
		return true
	if absf(absf(x) - 165.0) < 7.5 or absf(absf(x) - 250.0) < 7.5:
		return true
	if absf(absf(z) - 190.0) < 7.5 or absf(absf(z) - 275.0) < 7.5:
		return true
	return false

func _building_overlaps_road(x: float, z: float, width: float, depth: float) -> bool:
	if absf(x) < 11.5 + width * 0.5 or absf(z) < 12.5 + depth * 0.5:
		return true
	for road_x in [-470.0, -420.0, -335.0, -250.0, -165.0, -80.0, 80.0, 165.0, 250.0, 335.0, 420.0, 470.0]:
		if absf(x - road_x) < 5.8 + width * 0.5:
			return true
	for road_z in [-430.0, -360.0, -275.0, -190.0, -105.0, 105.0, 190.0, 275.0, 350.0, 390.0]:
		if absf(z - road_z) < 7.5 + depth * 0.5:
			return true
	return false

func _create_landmarks() -> void:
	# Twin-arch office tower and skybridge: Central Heights.
	for side in [-1.0, 1.0]:
		var tower := BuildingFactory.create_building(22.0, 25.0, 18, 3, CITY_SEED + int(side * 17.0))
		tower.name = "MeridianCurtainWallTower"
		tower.position = Vector3(side * 24.0, 0, -140)
		add_child(tower)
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
			_add_box_prop(Vector3(-402 + float(column) * 16, 2.6 + float(row % 2) * 5.2, 126 + float(row) * 16), Vector3(14.0, 5.0, 14.0), container_color, "FreightContainer", true)
	landmarks.append({"name": "Old Harbor Crane", "position": Vector3(-353, 0, 135)})

	# Hilltop water tower: Westbrook.
	_cylinder_prop(Vector3(-302, 8.0, -236), 0.75, 16.0, Color("777e79"), "WaterTowerLeg")
	_cylinder_prop(Vector3(-302, 17.5, -236), 8.0, 4.2, Color("69838a"), "WaterTowerTank")
	_add_box_prop(Vector3(-302, 20.0, -236), Vector3(17.0, 0.6, 0.55), Color("d4d8c8"), "WaterTowerName")
	landmarks.append({"name": "Westbrook Water Tower", "position": Vector3(-302, 0, -236)})

	# Circular shopping hall: Neon Market.
	_cylinder_prop(Vector3(295, 4.2, -153), 30.0, 8.0, Color("625f68"), "AsterArcade")
	_cylinder_prop(Vector3(295, 8.5, -153), 24.0, 1.0, Color("38c8b5"), "ArcadeRoofRing")
	for index in range(12):
		var angle := TAU * float(index) / 12.0
		var position := Vector3(295 + cos(angle) * 27.0, 15.0, -153 + sin(angle) * 27.0)
		_add_box_prop(position, Vector3(1.6, 22.0, 2.0), Color("ff9c5e") if index % 2 == 0 else Color("38c8b5"), "ArcadeLightBlade")
	landmarks.append({"name": "Neon Market Arcade", "position": Vector3(295, 0, -153)})

	# North Ridge lookout, radio mast and switchback viewpoint.
	_add_box_prop(Vector3(28, 8, -463), Vector3(34, 1.3, 24), Color("87918b"), "RidgeLookout", true)
	_cylinder_prop(Vector3(28, 22, -463), 0.55, 26.0, Color("a5a59b"), "RadioMast")
	landmarks.append({"name": "North Ridge Lookout", "position": Vector3(28, 0, -463)})

	# Coastal lighthouse, boardwalk and marina pontoons.
	_cylinder_prop(Vector3(436, 10.0, 318), 4.4, 20.0, Color("e3e1d4"), "AsterLighthouse")
	_cylinder_prop(Vector3(436, 20.0, 318), 4.0, 2.3, Color("38c8b5"), "LighthouseCap")
	_add_box_prop(Vector3(436, 16.5, 313.5), Vector3(8.9, 1.3, 0.16), Color("79d5d0"), "LighthouseWindow")
	_add_box_prop(Vector3(402, 0.3, 318), Vector3(5.5, 0.45, 38), Color("957c5b"), "WaterfrontBoardwalk", true)
	for index in range(4):
		_add_box_prop(Vector3(345 + float(index) * 17, -0.6, 310), Vector3(9, 0.5, 42), Color("706854"), "MarinaPontoon", true)
	landmarks.append({"name": "Sunset Point Lighthouse", "position": Vector3(436, 0, 318)})

func _create_city_furniture() -> void:
	for x in range(-440, 441, 80):
		for z in range(-350, 351, 80):
			var sign_position := Vector3(float(x), 0.0, float(z))
			if _position_clear_of_roads(sign_position, 1.0):
				var sign_post := sign_position + Vector3.UP * 2.5
				_sign_pole_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.12, 5.0, 0.12)), sign_post))
				_sign_panel_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.66, 0.34, 0.08)), sign_post + Vector3(0, 2.2, 0)))
				_register_exclusion_circle(sign_position, 0.8, "street_sign")
				_add_chunked_cylinder_collision(sign_position + Vector3.UP * 2.5, 0.08, 5.0, false)
				_add_chunked_box_collision(sign_position + Vector3.UP * 4.7, Vector3(0.66, 0.34, 0.08), false)
	for x in range(-480, 481, 90):
		for side in [-14.0, 14.0]:
			var light_position := Vector3(float(x), 0, side)
			if _position_clear_of_roads(light_position, 0.8):
				_add_streetlight(light_position)
	for z in range(-480, 481, 95):
		for side in [-14.0, 14.0]:
			var light_position := Vector3(side, 0, float(z))
			if _position_clear_of_roads(light_position, 0.8):
				_add_streetlight(light_position)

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
	for x in range(-500, 501, 30):
		for z in range(-460, 451, 34):
			var position := Vector3(
				float(x) + _rng.randf_range(-8, 8),
				0.0,
				float(z) + _rng.randf_range(-8, 8)
			)
			if _rng.randf() < 0.26 and is_tree_position_clear(position):
				vegetation_positions.append(position)
				vegetation_scales.append(_rng.randf_range(0.78, 1.28))
	trunk_multimesh.instance_count = vegetation_positions.size()
	foliage_multimesh.instance_count = vegetation_positions.size()
	for tree_index in range(vegetation_positions.size()):
		var position: Vector3 = vegetation_positions[tree_index]
		var scale_value: float = vegetation_scales[tree_index]
		var tree_transform := Transform3D(Basis.IDENTITY.scaled(Vector3(scale_value, scale_value, scale_value)), position + Vector3.UP * 1.4 * scale_value)
		trunk_multimesh.set_instance_transform(tree_index, tree_transform)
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
	foliage.material_override = _make_material(Color("355847"), 0.95)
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

func _add_streetlight(position: Vector3) -> void:
	_register_exclusion_circle(position, 0.9, "streetlight")
	_streetlight_pole_transforms.append(
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.10, 3.8, 0.10)), position + Vector3(0, 3.8, 0))
	)
	_streetlight_arm_transforms.append(
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.16, 0.14, 2.6)), position + Vector3(0, 7.6, -1.3))
	)
	_streetlight_lamp_transforms.append(
		Transform3D(Basis.IDENTITY.scaled(Vector3(0.52, 0.15, 0.5)), position + Vector3(0, 7.6, -2.4))
	)
	_add_chunked_cylinder_collision(position + Vector3.UP * 3.8, 0.08, 7.6, false)
	_add_chunked_box_collision(position + Vector3(0, 7.6, -1.3), Vector3(0.16, 0.14, 2.6), false)

func _add_parked_car(position: Vector3, yaw: float) -> void:
	if not _position_clear_of_roads(position, 2.5):
		return
	_register_exclusion_circle(position, 2.6, "parked_vehicle")
	var car := StaticBody3D.new()
	car.name = "ParkedPortAsterVehicle"
	car.position = position
	car.rotation.y = yaw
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
	add_child(car)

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

