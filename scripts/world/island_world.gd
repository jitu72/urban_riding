extends MapWorld

# Static roads are batched per cell. Only nearby blocks carry mesh and collision data.
const CELL := 200.0
var active_tree_collision_count:=0
var _environment:Environment
var _sun:DirectionalLight3D
var _rain:GPUParticles3D
var _asphalt_material:ShaderMaterial
var _sidewalk_material:StandardMaterial3D
var _lamps:StandardMaterial3D
var _facade:=BuildingFactory.city_material()

var _buckets:Dictionary={}
var _loaded:Dictionary={}
var _last:=Vector2i(999,999)
var _shore:Image
var _shore_texture:Texture2D
var _data:Dictionary={}
var _cooldown:=0.0
var _debug:=false
var _water:ShaderMaterial
var _park:=StandardMaterial3D.new()
var _paint:=StandardMaterial3D.new()
var _details:=StandardMaterial3D.new()
var _ways:Dictionary={}
var _objects:Dictionary={}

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

func configure(definition: MapDefinition) -> bool:
	if not super.configure(definition):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(definition.map_data_path))
	if not data is Dictionary:
		return false
	_data = data
	for key in ["roads", "buildings", "trees", "lamps", "green", "water", "paths", "rails", "stops"]:
		if not _data.get(key) is Array:
			return false
	if _data.stops.size() != definition.spawn_names.size() or _data.stops.is_empty():
		return false
	_shore = Image.load_from_file(ProjectSettings.globalize_path(definition.water_mask_path))
	if _shore == null or _shore.is_empty():
		return false
	_shore_texture = ImageTexture.create_from_image(_shore)
	return true

func get_map_bounds() -> Rect2:
	return map_definition.map_bounds

func get_map_atlas() -> Texture2D:
	return map_definition.map_atlas if map_definition != null else null

func get_default_spawn_transform() -> Transform3D:
	var starts := get_start_locations()
	return starts[0]["transform"]

func get_start_locations() -> Array[Dictionary]:
	var starts: Array[Dictionary] = []
	for stop in _data.stops:
		if stop is Array and stop.size() >= 4:
			starts.append({
				"name": String(stop[0]),
				"transform": Transform3D(
					Basis(Vector3.UP, float(stop[3])),
					Vector3(float(stop[1]), 0.82, float(stop[2]))
				),
			})
	return starts

func get_safe_vehicle_spawn_transform(requested_position: Vector3, requested_yaw: float) -> Transform3D:
	if (
		not requested_position.is_finite()
		or not map_definition.map_bounds.has_point(Vector2(requested_position.x, requested_position.z))
		or in_water(requested_position)
	):
		return get_default_spawn_transform()
	var point := Vector2(requested_position.x, requested_position.z)
	for row in _data.buildings:
		var ring := PackedVector2Array()
		for i in range(0, row[3].size(), 2):
			ring.append(Vector2(row[3][i], row[3][i + 1]))
		if Geometry2D.is_point_in_polygon(point, ring):
			return get_default_spawn_transform()
	var closest := _nearest_road_point(requested_position)
	if closest.is_empty() or float(closest["distance"]) > 42.0:
		return get_default_spawn_transform()
	var yaw := wrapf(requested_yaw, -PI, PI) if is_finite(requested_yaw) else 0.0
	var safe: Vector3 = closest.position
	if closest.distance < 1.8:
		safe = Vector3(point.x, 0, point.y)
	return Transform3D(Basis(Vector3.UP, yaw), safe + Vector3.UP * 0.82)

func _nearest_road_point(position: Vector3) -> Dictionary:
	var nearest: Dictionary = {}
	var best_distance := INF
	for route in road_graph:
		for index in range(1, route.size()):
			var start_point: Vector3 = route[index - 1]
			var end_point: Vector3 = route[index]
			var line := Vector2(end_point.x - start_point.x, end_point.z - start_point.z)
			if line.length_squared() < 0.0001:
				continue
			var origin := Vector2(start_point.x, start_point.z)
			var amount := clampf((Vector2(position.x, position.z) - origin).dot(line) / line.length_squared(), 0.0, 1.0)
			var road_point := start_point.lerp(end_point, amount)
			var distance := Vector2(position.x, position.z).distance_to(Vector2(road_point.x, road_point.z))
			if distance < best_distance and not in_water(road_point):
				best_distance = distance
				nearest = {"position": road_point, "distance": distance}
	return nearest

func get_world_debug_stats() -> String:
	return "%s\nROADS %d\nBUILDINGS %d\nTREES %d\nCHUNKS %d" % [
		map_definition.display_name, road_graph.size(), _data.buildings.size(), _data.trees.size(), _loaded.size()
	]

func _landmarks() -> void:
	pass

func _bridge(_a: Vector3, _b: Vector3, _width: float, _marks: Batch) -> void:
	pass

func _ready()->void:
	_create_environment()
	_create_road_materials()
	_create_rain()
	_lamps=_make_material(Color("ffdda4"),0.4,true)
	_paint.vertex_color_use_as_albedo=true
	_details.vertex_color_use_as_albedo=true
	_park.albedo_color=Color("637b42")
	for mat:StandardMaterial3D in [_paint,_details,_park]:
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_facade.shader.code=_facade.shader.code.replace("shader_type spatial;","shader_type spatial;\nrender_mode cull_disabled;")
	_asphalt_material.shader.code=_asphalt_material.shader.code.replace("shader_type spatial;","shader_type spatial;\nrender_mode cull_disabled;")
	_water=ShaderMaterial.new()
	_water.shader=Shader.new()
	_water.shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D shore : filter_linear, repeat_disable;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
void fragment(){
	float wave=sin(dot(p,vec2(1.2,2.7))+TIME*1.7)*sin(dot(p,vec2(.85,-.91))+TIME);
	ALBEDO=mix(vec3(.015,.105,.14),vec3(.055,.32,.36),.47+.30*wave);
	ROUGHNESS=.26+.08*wave;
	METALLIC=.19;
	if(texture(shore,UV).r<.5){
		ALBEDO=vec3(.25,.24,.18);
		ROUGHNESS=.98;
		METALLIC=0.;
	}
}
"""
	var data: Dictionary = _data
	if data.is_empty():
		push_error("Liberty City world was not configured before it entered the scene tree.")
		return
	_landmarks()
	_flat_base()
	_polygons(data.green,-0.022,_park)
	_polygons(data.water,-0.055,_water)
	for row in data.roads:
		var line:=_line(row[6],0.0)
		road_graph.append(line)
		_street(line,row[2],row[4]==1,row[3])
	for row in data.paths:
		_street(_line(row,-0.02),1.7,false,"",1)
	for row in data.rails:
		_street(_line(row,-0.012),2.0,false,"",2)
	for bucket in _ways.values():
		bucket[0].draw(self,_asphalt_material)
		bucket[1].draw(self,_paint)
	_ways.clear()
	for b in data.buildings:
		var key:=_cell(Vector3(b[3][0],0,b[3][1]))
		if not _buckets.has(key):_buckets[key]=[]
		_buckets[key].append(b)
	for kind in ["trees","lamps"]:
		for item in data[kind]:
			var p:=Vector3(item[0],0,item[1])
			var key:=_cell(p)
			if not _objects.has(key):_objects[key]=[]
			_objects[key].append([kind,p])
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
	mesh.size = get_map_bounds().size
	var base:=MeshInstance3D.new()
	base.mesh=mesh
	var center := get_map_bounds().get_center()
	base.position = Vector3(center.x, -0.067, center.y)
	_water.set_shader_parameter("shore",_shore_texture)
	base.material_override=_water
	add_child(base)

func _line(raw:Array,y:float)->PackedVector3Array:
	var result:=PackedVector3Array()
	for i in range(0,raw.size(),2):
		result.append(Vector3(raw[i],y,raw[i+1]))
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
			if title=="Coast" or bridge:
				for s in [-1,1]:
					var off:Vector3=side*s*(w/2-0.25)+Vector3.UP*0.019
					marks.ribbon(a+off,b+off,0.12,Color("ebd080"))
		if bridge:
			_bridge(a, b, w, marks)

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
		# Roof parapets and ground-floor bands share the facade batch.
		for i in top.size():
			var a := top[i-1]
			var b := top[i]
			var normal := (b-a).cross(Vector3.UP).normalized()
			var trim := col.darkened(0.32)
			faces.quad(a,b,b+Vector3.UP*0.38,a+Vector3.UP*0.38,normal,trim)
			if rise.y > 6.0:
				var offset := Vector3.UP * 3.1 - rise + normal * 0.08
				faces.quad(a+offset,b+offset,b+offset+Vector3.UP*0.26,a+offset+Vector3.UP*0.26,normal,trim)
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

func set_debug_visualization(on:bool)->void:
	_debug=on
	get_tree().debug_collisions_hint=on

func in_water(p:Vector3)->bool:
	var uv:Vector2=(Vector2(p.x,p.z)-map_definition.map_bounds.position)/map_definition.map_bounds.size
	if uv.x<0.0 or uv.y<0.0 or uv.x>=1.0 or uv.y>=1.0:return true
	var pixel:=Vector2i(uv*Vector2(_shore.get_size()))
	return _shore.get_pixelv(pixel).r>0.5

func _process(delta:float)->void:
	if cycle_enabled:
		time_of_day=fposmod(time_of_day+delta*cycle_speed/60.0,24.0)
		_apply_time()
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

func _make_material(color: Color, roughness: float, emissive: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emissive:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.8
	return material