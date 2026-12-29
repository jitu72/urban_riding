extends Node3D
class_name FerrisWheel

## Procedural, reusable waterfront Ferris wheel. All geometry is generated with
## shared materials and MultiMesh batches so it stays affordable on integrated GPUs.

@export_group("Geometry")
@export_range(8.0, 32.0, 0.5) var radius := 16.0
@export_range(16, 24) var cabin_count := 20

@export_group("Motion")
## Seconds for one complete revolution (90 s by default).
@export_range(10.0, 300.0, 1.0) var period_seconds := 90.0

@export_group("Lighting")
@export var lights_enabled := true
@export_range(0.0, 8.0, 0.1) var led_energy := 2.5
@export_range(0.0, 24.0, 0.5) var night_starts_at := 18.5
@export_range(0.0, 24.0, 0.5) var night_ends_at := 6.0

@export_group("Visibility")
## Small structural details (truss bracing, deck railings) are culled past this
## distance; the main frame, spokes and cabins remain visible at all distances.
@export_range(80.0, 1000.0, 10.0) var detail_lod_distance := 300.0
## Time of day used when the wheel is not a child of a MapWorld (e.g. editor preview).
@export_range(0.0, 24.0, 0.5) var standalone_hour := 12.0

const PALETTE := [
	Color("#f35c48"), Color("#f9bd42"), Color("#40acbb"),
	Color("#346eae"), Color("#e885ac"), Color("#8fc56b"),
]

var phase := 0.0
var rotor: Node3D
var cabins: MultiMesh
var lamps: MultiMeshInstance3D
var supports: StaticBody3D
var night_lights: Node3D
var world: MapWorld

var _steel := StandardMaterial3D.new()
var _led_material := ShaderMaterial.new()
var _block := BoxMesh.new()
var _anchors := PackedVector3Array()
var _hub_glow: OmniLight3D
var _deck_glow: OmniLight3D
var _lod_nodes: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	world = get_parent() as MapWorld
	# Radius is expressed in base units (16 m); one scale factor keeps collisions,
	# light ranges and LOD distances proportional for any configured size.
	scale = Vector3.ONE * (radius / 16.0)
	_steel.vertex_color_use_as_albedo = true
	_steel.metallic = 0.38
	_steel.roughness = 0.54
	_block.material = _steel

	supports = StaticBody3D.new()
	supports.name = "FerrisWheelStructure"
	add_child(supports)

	var frame := Node3D.new()
	frame.name = "SupportFrame"
	add_child(frame)

	rotor = Node3D.new()
	rotor.name = "Rotor"
	rotor.position.y = 20.0
	add_child(rotor)

	night_lights = Node3D.new()
	night_lights.name = "NightLights"
	add_child(night_lights)

	_build_shader()
	_build_supports(frame)
	_build_wheel()

	_hub_glow = OmniLight3D.new()
	_hub_glow.name = "HubGlow"
	_hub_glow.position = Vector3(0, 20, 0)
	_hub_glow.light_color = Color("#ffd9a0")
	_hub_glow.omni_range = 30.0
	_hub_glow.shadow_enabled = false
	night_lights.add_child(_hub_glow)

	_deck_glow = OmniLight3D.new()
	_deck_glow.name = "BoardingGlow"
	_deck_glow.position = Vector3(0, 3.4, 0)
	_deck_glow.light_color = Color("#9ad9ff")
	_deck_glow.omni_range = 24.0
	_deck_glow.shadow_enabled = false
	night_lights.add_child(_deck_glow)

	_apply_lod()
	_process(0.0)


func _build_shader() -> void:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
	render_mode unshaded;
	uniform float energy;
	uniform float sectors = 20.0;
	uniform float chase_speed = 1.7;
	varying float spoke_angle;
	void vertex() {
		// Bulbs are batched in 14-instance blocks per cabin sector (2 rims x 7 bulbs).
		spoke_angle = float(INSTANCE_ID / 14) * 6.2831853 / sectors;
	}
	void fragment() {
		float wave = 0.65 + 0.35 * sin(spoke_angle * 4.0 - TIME * chase_speed);
		float shimmer = 0.85 + 0.15 * sin(TIME * 3.1 + spoke_angle * 13.0);
		ALBEDO = COLOR.rgb * (0.75 + wave * shimmer * energy);
	}"""
	_led_material.shader = shader
	_led_material.set_shader_parameter("energy", led_energy)
	_led_material.set_shader_parameter("sectors", float(cabin_count))


func _build_supports(parent: Node3D) -> void:
	var frame: Array[Transform3D] = []
	var colors: Array[Color] = []
	var detail: Array[Transform3D] = []
	var detail_colors: Array[Color] = []
	var navy := Color("#334e60")
	var enamel := Color("#ece2bf")
	# Raised boarding deck and retaining apron.
	_box(frame, colors, Vector3(0, 0.55, 0), Vector3(37, 1.3, 12), Color("#bb9675"), true)
	for side in [-1, 1]:
		var axle := Vector3(0, 20, side * 2.55)
		for end in [-1, 1]:
			var foot := Vector3(end * 9.5, 1.2, side * 4.6)
			_beam(frame, colors, foot, axle, 0.8, navy, true)
			_box(frame, colors, foot, Vector3(1.8, 0.42, 1.8), enamel, true)
		# Cross brace between the two A-frame legs.
		_beam(frame, colors, Vector3(-6, 8, side * 3.9), Vector3(6, 8, side * 3.9), 0.42, navy, true)
		# Platform safety rails (detail LOD tier).
		for height in [1.8, 2.5]:
			_beam(detail, detail_colors, Vector3(-18, height, side * 5.8), Vector3(18, height, side * 5.8), 0.1, enamel)
		for x in range(-18, 19, 3):
			_beam(detail, detail_colors, Vector3(x, 1.2, side * 5.8), Vector3(x, 2.5, side * 5.8), 0.1, navy)
	_batch(parent, _block, frame, colors)
	_lod_nodes.append(_batch(parent, _block, detail, detail_colors))


func _build_wheel() -> void:
	var rims: Array[Transform3D] = []
	var rim_colors: Array[Color] = []
	var lattice: Array[Transform3D] = []
	var lattice_colors: Array[Color] = []
	var bulbs: Array[Transform3D] = []
	var bulb_colors: Array[Color] = []
	var navy := Color("#334e60")
	var enamel := Color("#ece2bf")
	for i in cabin_count:
		var radial := Vector3(cos(TAU * i / cabin_count), sin(TAU * i / cabin_count), 0)
		var next := radial.rotated(Vector3.BACK, TAU / cabin_count)
		_anchors.append(radial * 16.0)
		for side in [-1, 1]:
			var rim: Vector3 = Vector3.BACK * side * 1.65
			_beam(rims, rim_colors, radial * 16.0 + rim, next * 16.0 + rim, 0.32, enamel)
			_beam(rims, rim_colors, radial * 0.85 + rim, radial * 16.0 + rim, 0.19, enamel)
			_beam(lattice, lattice_colors, radial * 14.8 + rim, next * 14.8 + rim, 0.16, navy)
			_beam(lattice, lattice_colors, radial * 14.8 + rim, next * 16.0 + rim, 0.13, navy)
			var bulb_color: Color = PALETTE[i % PALETTE.size()]
			for j in range(1, 7):
				_box(bulbs, bulb_colors, radial * (j * 2.55) + rim * 1.12, Vector3.ONE * 0.31, bulb_color)
			# Perimeter bulbs complete the illuminated circle.
			_box(bulbs, bulb_colors, radial * 16.0 + rim * 1.12, Vector3.ONE * 0.34, PALETTE[(i + 2) % PALETTE.size()])
		# Cross axle tying the two wheel rims together at every cabin pivot.
		_beam(rims, rim_colors, radial * 16.0 - Vector3.BACK * 1.7, radial * 16.0 + Vector3.BACK * 1.7, 0.24, navy)
	_batch(rotor, _block, rims, rim_colors)
	_lod_nodes.append(_batch(rotor, _block, lattice, lattice_colors))

	var hub := CylinderMesh.new()
	hub.top_radius = 1.5
	hub.bottom_radius = 1.5
	hub.height = 6.2
	hub.material = _steel
	_batch(rotor, hub, [Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)], [Color("#ce7450")])

	cabins = _batch(rotor, _cabin_mesh(), [], []).multimesh
	cabins.instance_count = cabin_count
	# Instances sweep the entire disc, including between culling updates.
	cabins.custom_aabb = AABB(Vector3(-18.5, -20.5, -3.2), Vector3(37, 41, 6.4))
	for i in cabin_count:
		cabins.set_instance_color(i, PALETTE[i % PALETTE.size()])

	lamps = _batch(rotor, _block, bulbs, bulb_colors)
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.material_override = _led_material


func _apply_lod() -> void:
	for view in _lod_nodes:
		view.visibility_range_end = detail_lod_distance
		view.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


func _process(delta: float) -> void:
	phase = fposmod(phase + TAU * delta / maxf(period_seconds, 0.01), TAU)
	rotor.rotation.z = phase
	# Counter-rotation keeps every gondola level while the rotor turns.
	var upright := Basis(Vector3.BACK, -phase)
	for i in cabin_count:
		cabins.set_instance_transform(i, Transform3D(upright, _anchors[i]))

	var hour := world.time_of_day if is_instance_valid(world) else standalone_hour
	var night := lights_enabled and (hour >= night_starts_at or hour < night_ends_at)
	lamps.visible = night
	night_lights.visible = night
	if night:
		var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.0017)
		_hub_glow.light_energy = led_energy * 1.1 * pulse
		_deck_glow.light_energy = led_energy * 0.75 * pulse


func _batch(parent: Node3D, mesh: Mesh, poses: Array[Transform3D], colors: Array[Color]) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = poses.size()
	for i in poses.size():
		multi.set_instance_transform(i, poses[i])
		multi.set_instance_color(i, colors[i])
	var view := MultiMeshInstance3D.new()
	view.multimesh = multi
	parent.add_child(view)
	return view


func _part(poses: Array[Transform3D], colors: Array[Color], center: Vector3, basis: Basis, size_m: Vector3, color: Color, solid: bool) -> void:
	poses.append(Transform3D(basis.scaled_local(size_m), center))
	colors.append(color)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size_m
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.transform = Transform3D(basis, center)
		supports.add_child(collider)


func _box(poses: Array[Transform3D], colors: Array[Color], center: Vector3, size_m: Vector3, color: Color, solid := false) -> void:
	_part(poses, colors, center, Basis.IDENTITY, size_m, color, solid)


func _beam(poses: Array[Transform3D], colors: Array[Color], a: Vector3, b: Vector3, width: float, color: Color, solid := false) -> void:
	var basis := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	_part(poses, colors, (a + b) * 0.5, basis, Vector3(width, a.distance_to(b), width), color, solid)


func _cabin_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Open windows between the enamel body and canopy keep silhouettes legible.
	for part in [[Vector3(0, -1.95, 0), Vector3(2.45, 1.15, 2.15)],
			[Vector3(0, -0.48, 0), Vector3(2.6, 0.18, 2.3)],
			[Vector3(0, -0.23, 0), Vector3(0.22, 0.52, 0.22)]]:
		surface.append_from(_block, 0, Transform3D(Basis.from_scale(part[1]), part[0]))
	for x in [-1.1, 1.1]:
		for z in [-0.93, 0.93]:
			surface.append_from(_block, 0, Transform3D(Basis.from_scale(Vector3(0.13, 1.0, 0.13)), Vector3(x, -0.98, z)))
	surface.set_material(_steel)
	return surface.commit()
