extends Node3D
class_name VehicleVisuals

var _paint := Color("587f78")
var _paint_materials: Array[StandardMaterial3D] = []
var _wheel_pivots: Array[Node3D] = []
var _wheel_meshes: Array[MeshInstance3D] = []
var _headlamps: Array[SpotLight3D] = []
var _reverse_lights: Array[MeshInstance3D] = []
var _steering_wheel: Node3D
var _speed_display: Label3D
var _rpm_display: Label3D
var _driver_eye_anchor: Marker3D

func _ready() -> void:
	_build_model()

func configure(paint: Color, lights_enabled: bool) -> void:
	_paint = paint
	if is_inside_tree():
		set_paint(paint)
		set_headlights(lights_enabled)

func set_paint(paint: Color) -> void:
	_paint = paint
	for material in _paint_materials:
		material.albedo_color = paint

func set_headlights(enabled: bool) -> void:
	for light in _headlamps:
		light.visible = enabled

func update_wheels(steer: float, spin: float, _speed: float, _drifting: bool, suspension_compressions: PackedFloat32Array) -> void:
	for index in range(_wheel_pivots.size()):
		_wheel_pivots[index].rotation.y = -steer if index < 2 else 0.0
		_wheel_meshes[index].rotation.x = spin
		if index < suspension_compressions.size():
			_wheel_pivots[index].position.y = -0.12 - 0.34 + suspension_compressions[index]
	if is_instance_valid(_steering_wheel):
		_steering_wheel.rotation.z = -steer * 1.8

func set_reverse_lights(enabled: bool) -> void:
	for light in _reverse_lights:
		light.visible = enabled

func update_instruments(speed_kmh: float, rpm: float, gear: String) -> void:
	if is_instance_valid(_speed_display):
		_speed_display.text = "%03d" % roundi(absf(speed_kmh))
	if is_instance_valid(_rpm_display):
		_rpm_display.text = "%s  %04d RPM" % [gear, roundi(rpm)]

func _build_model() -> void:
	if get_child_count() > 0:
		return
	var body_mat := _material(_paint, 0.37, 0.05, 0.0)
	body_mat.vertex_color_use_as_albedo = true
	var shadow_mat := _material(Color("10191f"), 0.78)
	var glass_mat := _material(Color(0.12, 0.30, 0.35, 0.18), 0.10, 0.14)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bright_glass := _material(Color("9ab8b8"), 0.23, 0.22, 0.16)
	var trim_mat := _material(Color("a8b7b7"), 0.36, 0.48)
	var tire_mat := _material(Color("15191c"), 0.94)
	var rim_mat := _material(Color("b4c3c4"), 0.28, 0.52)
	var red_mat := _material(Color("dc3f3b"), 0.27, 0.08, 0.62)
	var reverse_mat := _material(Color("e6f4f1"), 0.2, 0.0, 0.8)
	var warm_mat := _material(Color("fff0c1"), 0.22, 0.08, 0.48)
	var black_mat := _material(Color("111518"), 0.67)

	_box("Underbody", Vector3(0, 0.11, 0.02), Vector3(1.70, 0.27, 3.92), shadow_mat)
	_add_body_shell(body_mat)
	_box("Front bumper", Vector3(0, 0.29, -2.04), Vector3(1.70, 0.24, 0.19), body_mat)
	_box("Rear bumper", Vector3(0, 0.29, 2.04), Vector3(1.70, 0.24, 0.19), body_mat)
	_box("Roof", Vector3(0, 1.35, 0.08), Vector3(1.25, 0.13, 1.02), body_mat)
	_add_cabin_glass(glass_mat, body_mat)

	for side in [-1.0, 1.0]:
		_box("Door seam", Vector3(side * 0.895, 0.48, 0.20), Vector3(0.018, 0.42, 0.025), shadow_mat)
		_box("Front door handle", Vector3(side * 0.91, 0.56, -0.30), Vector3(0.036, 0.045, 0.16), trim_mat)
		_box("Rear door handle", Vector3(side * 0.91, 0.56, 0.72), Vector3(0.036, 0.045, 0.16), trim_mat)
		_box("Side mirror housing", Vector3(side * 0.89, 0.93, -0.80), Vector3(0.20, 0.13, 0.24), body_mat)
		_box("Mirror glass", Vector3(side * 0.995, 0.94, -0.80), Vector3(0.018, 0.075, 0.15), bright_glass)
		_box("Sculpted sill", Vector3(side * 0.89, 0.18, 0.02), Vector3(0.07, 0.14, 2.72), shadow_mat)
		_add_wheel_arch(side, -1.34, shadow_mat, trim_mat)
		_add_wheel_arch(side, 1.34, shadow_mat, trim_mat)

	# Front face is toward negative Z.
	_box("Front grille surround", Vector3(0, 0.39, -2.135), Vector3(0.72, 0.21, 0.045), trim_mat)
	_box("Front grille insert", Vector3(0, 0.39, -2.164), Vector3(0.60, 0.15, 0.035), black_mat)
	for bar in range(5):
		_box("Grille slat", Vector3(0, 0.33 + float(bar) * 0.03, -2.185), Vector3(0.57, 0.009, 0.015), trim_mat)
	for side in [-1.0, 1.0]:
		_box("Headlamp housing", Vector3(side * 0.58, 0.53, -2.11), Vector3(0.42, 0.17, 0.10), black_mat)
		_box("Headlamp lens", Vector3(side * 0.58, 0.53, -2.17), Vector3(0.34, 0.11, 0.035), warm_mat)
		_box("Turn signal", Vector3(side * 0.81, 0.47, -2.13), Vector3(0.08, 0.11, 0.05), _material(Color("ef9a42"), 0.25, 0.0, 0.25))
		_box("Tail lamp housing", Vector3(side * 0.63, 0.52, 2.105), Vector3(0.48, 0.22, 0.07), black_mat)
		_box("Tail lamp lens", Vector3(side * 0.63, 0.53, 2.15), Vector3(0.36, 0.15, 0.035), red_mat)
		var reverse_light := _box("ReverseLamp", Vector3(side * 0.63, 0.42, 2.185), Vector3(0.16, 0.045, 0.035), reverse_mat)
		reverse_light.visible = false
		_reverse_lights.append(reverse_light)
		_box("Exhaust tip", Vector3(side * 0.53, 0.17, 2.16), Vector3(0.15, 0.09, 0.20), trim_mat)
		_box("Seat", Vector3(side * 0.36, 0.66, 0.18), Vector3(0.48, 0.34, 0.45), shadow_mat)
		_box("Seat back", Vector3(side * 0.36, 0.95, 0.34), Vector3(0.48, 0.48, 0.15), shadow_mat)
	_box("Dashboard", Vector3(0, 0.65, -0.85), Vector3(1.28, 0.11, 0.28), black_mat)
	_box("Instrument binnacle", Vector3(-0.18, 0.76, -0.73), Vector3(0.40, 0.09, 0.10), shadow_mat)
	_add_cockpit_controls(black_mat, trim_mat)
	_driver_eye_anchor = Marker3D.new()
	_driver_eye_anchor.name = "DriverEye"
	_driver_eye_anchor.position = Vector3(0.0, 1.05, 0.18)
	add_child(_driver_eye_anchor)
	_box("Front license plate", Vector3(0, 0.25, -2.16), Vector3(0.44, 0.11, 0.025), trim_mat)
	_box("Rear license plate", Vector3(0, 0.35, 2.14), Vector3(0.44, 0.11, 0.025), trim_mat)
	_box("Rear hatch glass divider", Vector3(0, 0.75, 1.82), Vector3(1.30, 0.055, 0.04), shadow_mat)
	var badge := Label3D.new()
	badge.name = "AsterTailgateBadge"
	badge.text = "ASTER"
	badge.font_size = 24
	badge.pixel_size = 0.0025
	badge.position = Vector3(0, 0.59, 2.16)
	badge.modulate = Color("c9d7d4")
	add_child(badge)

	for index in range(4):
		_build_wheel(index, tire_mat, rim_mat, trim_mat, black_mat)

	for side in [-1.0, 1.0]:
		var headlight := SpotLight3D.new()
		headlight.name = "Headlight"
		headlight.position = Vector3(side * 0.60, 0.52, -1.95)
		headlight.spot_range = 38.0
		headlight.spot_angle = 33.0
		headlight.light_energy = 1.25
		headlight.light_color = Color("fff0cf")
		headlight.shadow_enabled = false
		add_child(headlight)
		_headlamps.append(headlight)
	_set_body_color(_paint)

func _add_cockpit_controls(dashboard_material: Material, trim_material: Material) -> void:
	_steering_wheel = Node3D.new()
	_steering_wheel.name = "SteeringWheel"
	_steering_wheel.position = Vector3(0.35, 0.90, -0.55)
	add_child(_steering_wheel)

	var wheel_material := _material(Color("314447"), 0.40, 0.18)
	var wheel_rim := MeshInstance3D.new()
	wheel_rim.name = "SteeringWheelRim"
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.145
	rim_mesh.outer_radius = 0.175
	rim_mesh.rings = 8
	rim_mesh.ring_segments = 32
	wheel_rim.mesh = rim_mesh
	wheel_rim.rotation.x = PI * 0.5
	wheel_rim.material_override = wheel_material
	_steering_wheel.add_child(wheel_rim)
	var steering_column := MeshInstance3D.new()
	steering_column.name = "SteeringColumn"
	var column_mesh := CylinderMesh.new()
	column_mesh.top_radius = 0.035
	column_mesh.bottom_radius = 0.035
	column_mesh.height = 0.26
	steering_column.mesh = column_mesh
	steering_column.position = Vector3(0.0, 0.0, -0.12)
	steering_column.rotation.x = PI * 0.5
	steering_column.material_override = wheel_material
	_steering_wheel.add_child(steering_column)

	var hub := MeshInstance3D.new()
	hub.name = "SteeringWheelHub"
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.052
	hub_mesh.bottom_radius = 0.052
	hub_mesh.height = 0.07
	hub.mesh = hub_mesh
	hub.rotation.x = PI * 0.5
	hub.material_override = dashboard_material
	_steering_wheel.add_child(hub)
	_box("SteeringWheelSpoke", Vector3(0, -0.065, 0), Vector3(0.03, 0.14, 0.03), trim_material, _steering_wheel)
	var left_spoke := _box("SteeringWheelSpoke", Vector3(-0.052, 0.028, 0), Vector3(0.11, 0.03, 0.03), trim_material, _steering_wheel)
	left_spoke.rotation.z = -0.48
	var right_spoke := _box("SteeringWheelSpoke", Vector3(0.052, 0.028, 0), Vector3(0.11, 0.03, 0.03), trim_material, _steering_wheel)
	right_spoke.rotation.z = 0.48

	var screen_material := _material(Color("10272a"), 0.28, 0.0, 0.22)
	_box("InstrumentScreen", Vector3(-0.18, 0.80, -0.69), Vector3(0.36, 0.105, 0.025), screen_material)
	_speed_display = _make_display_label("SpeedDisplay", "000", Vector3(-0.18, 0.815, -0.673), 32, Color("7fffe0"))
	_rpm_display = _make_display_label("RpmDisplay", "1  0850 RPM", Vector3(-0.18, 0.775, -0.673), 16, Color("b0c9c4"))

func _make_display_label(label: String, text_value: String, position_value: Vector3, size: int, color: Color) -> Label3D:
	var display := Label3D.new()
	display.name = label
	display.text = text_value
	display.font_size = size
	display.pixel_size = 0.0015
	display.position = position_value
	display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	display.modulate = color
	display.outline_size = 4
	add_child(display)
	return display

func _add_body_shell(material: StandardMaterial3D) -> void:
	var sections: Array[Dictionary] = [
		{"z": -2.08, "half": 0.75, "bottom": 0.19, "top": 0.35},
		{"z": -1.84, "half": 0.88, "bottom": 0.12, "top": 0.52},
		{"z": -1.08, "half": 0.87, "bottom": 0.12, "top": 0.64},
		{"z": -0.72, "half": 0.79, "bottom": 0.12, "top": 0.76},
		{"z": 0.80, "half": 0.81, "bottom": 0.12, "top": 0.69},
		{"z": 1.66, "half": 0.83, "bottom": 0.12, "top": 0.59},
		{"z": 2.08, "half": 0.73, "bottom": 0.20, "top": 0.38},
	]
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(sections.size() - 1):
		var first: Dictionary = sections[index]
		var second: Dictionary = sections[index + 1]
		var z0: float = first["z"]
		var z1: float = second["z"]
		var w0: float = first["half"]
		var w1: float = second["half"]
		var b0: float = first["bottom"]
		var b1: float = second["bottom"]
		var t0: float = first["top"]
		var t1: float = second["top"]
		_add_quad(builder, Vector3(-w0, b0, z0), Vector3(-w1, b1, z1), Vector3(-w1, t1, z1), Vector3(-w0, t0, z0), Color("8b9b99"))
		_add_quad(builder, Vector3(w0, b0, z0), Vector3(w0, t0, z0), Vector3(w1, t1, z1), Vector3(w1, b1, z1), Color("80918f"))
		_add_quad(builder, Vector3(-w0, t0, z0), Vector3(-w1, t1, z1), Vector3(w1, t1, z1), Vector3(w0, t0, z0), Color("aab6b0"))
		_add_quad(builder, Vector3(-w0, b0, z0), Vector3(w0, b0, z0), Vector3(w1, b1, z1), Vector3(-w1, b1, z1), Color("11191b"))
	var shell := MeshInstance3D.new()
	shell.name = "ShapedMonocoque"
	builder.generate_normals()
	shell.mesh = builder.commit()
	shell.material_override = material
	add_child(shell)

func _add_cabin_glass(glass_material: StandardMaterial3D, body_material: StandardMaterial3D) -> void:
	var roof_support := _box("CabinRoofSupport", Vector3(0, 1.27, 0.05), Vector3(1.28, 0.13, 0.95), body_material)
	roof_support.visible = false
	_add_panel(
		"RakedWindshield",
		PackedVector3Array([
			Vector3(-0.67, 0.75, -0.76), Vector3(0.67, 0.75, -0.76),
			Vector3(0.58, 1.29, -0.39), Vector3(-0.58, 1.29, -0.39),
		]),
		glass_material
	)
	_add_panel(
		"SlopedRearGlass",
		PackedVector3Array([
			Vector3(-0.58, 1.29, 0.55), Vector3(0.58, 1.29, 0.55),
			Vector3(0.70, 0.72, 1.12), Vector3(-0.70, 0.72, 1.12),
		]),
		glass_material
	)
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 0.755
		_add_panel(
			"FrontDoorGlass",
			PackedVector3Array([
				Vector3(x, 0.79, -0.73), Vector3(x, 0.82, 0.08),
				Vector3(side * 0.65, 1.28, 0.08), Vector3(side * 0.58, 1.28, -0.39),
			]),
			glass_material
		)
		_add_panel(
			"RearDoorGlass",
			PackedVector3Array([
				Vector3(x, 0.82, 0.14), Vector3(x, 0.73, 1.08),
				Vector3(side * 0.65, 1.28, 0.57), Vector3(side * 0.65, 1.28, 0.14),
			]),
			glass_material
		)
		var a_pillar := _box("A-Pillar", Vector3(side * 0.66, 1.02, -0.57), Vector3(0.10, 0.71, 0.12), body_material)
		a_pillar.rotation.x = 0.55
		_box("B-Pillar", Vector3(side * 0.765, 1.03, 0.11), Vector3(0.09, 0.60, 0.12), body_material)
		var c_pillar := _box("C-Pillar", Vector3(side * 0.67, 1.01, 0.84), Vector3(0.12, 0.71, 0.14), body_material)
		c_pillar.rotation.x = -0.62

func _add_wheel_arch(side: float, z_position: float, shadow: StandardMaterial3D, trim: StandardMaterial3D) -> void:
	var arch := MeshInstance3D.new()
	arch.name = "FlaredWheelArch"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.51
	torus.rings = 5
	torus.ring_segments = 24
	arch.mesh = torus
	arch.material_override = shadow
	arch.position = Vector3(side * 0.86, 0.30, z_position)
	arch.rotation.z = PI * 0.5
	add_child(arch)
	var lip := MeshInstance3D.new()
	lip.name = "WheelArchHighlight"
	lip.mesh = torus
	lip.material_override = trim
	lip.position = arch.position + Vector3(side * 0.045, 0, 0)
	lip.rotation = arch.rotation
	add_child(lip)

func _build_wheel(index: int, tire: Material, rim_material: Material, spoke_material: Material, hub_material: Material) -> void:
	var front := index < 2
	var side := -1.0 if index % 2 == 0 else 1.0
	var pivot := Node3D.new()
	pivot.name = "FrontWheelPivot" if front else "RearWheelPivot"
	pivot.position = Vector3(side * 0.84, -0.46, -1.34 if front else 1.34)
	add_child(pivot)
	_wheel_pivots.append(pivot)
	var wheel := MeshInstance3D.new()
	wheel.name = "Tire"
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.335
	wheel_mesh.bottom_radius = 0.335
	wheel_mesh.height = 0.25
	wheel_mesh.radial_segments = 32
	wheel.mesh = wheel_mesh
	wheel.material_override = tire
	wheel.rotation.z = PI * 0.5
	pivot.add_child(wheel)
	_wheel_meshes.append(wheel)
	var rim := MeshInstance3D.new()
	rim.name = "AlloyRim"
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 0.235
	rim_mesh.bottom_radius = 0.235
	rim_mesh.height = 0.27
	rim_mesh.radial_segments = 24
	rim.mesh = rim_mesh
	rim.material_override = rim_material
	rim.rotation.z = PI * 0.5
	pivot.add_child(rim)
	var outer_ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.205
	ring_mesh.outer_radius = 0.235
	ring_mesh.ring_segments = 8
	ring_mesh.rings = 24
	outer_ring.mesh = ring_mesh
	outer_ring.material_override = spoke_material
	outer_ring.rotation.z = PI * 0.5
	pivot.add_child(outer_ring)
	for spoke_index in range(8):
		var spoke := _box(
			"ForgedAlloySpoke",
			Vector3(side * 0.006, 0, 0),
			Vector3(0.042, 0.35, 0.04),
			spoke_material,
			pivot
		)
		spoke.rotation.x = float(spoke_index) * TAU / 8.0
		spoke.rotation.z = PI * 0.5
	var hub := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.078
	hub_mesh.bottom_radius = 0.078
	hub_mesh.height = 0.29
	hub.mesh = hub_mesh
	hub.material_override = hub_material
	hub.rotation.z = PI * 0.5
	pivot.add_child(hub)
	var tread_mesh := BoxMesh.new()
	tread_mesh.size = Vector3(0.21, 0.026, 0.042)
	var tread_batch := MultiMesh.new()
	tread_batch.transform_format = MultiMesh.TRANSFORM_3D
	tread_batch.mesh = tread_mesh
	tread_batch.instance_count = 24
	for tread_index in range(24):
		var angle := float(tread_index) * TAU / 24.0
		var tread_basis := Basis(Vector3.RIGHT, angle)
		var tread_transform := Transform3D(tread_basis, Vector3(0, cos(angle) * 0.332, sin(angle) * 0.332))
		tread_batch.set_instance_transform(tread_index, tread_transform)
	var treads := MultiMeshInstance3D.new()
	treads.name = "TireTreadPattern"
	treads.multimesh = tread_batch
	treads.material_override = tire
	pivot.add_child(treads)

func _add_panel(label: String, points: PackedVector3Array, material: Material) -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face_normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	for index in [0, 1, 2, 0, 2, 3]:
		builder.set_normal(face_normal)
		builder.add_vertex(points[index])
	var panel := MeshInstance3D.new()
	panel.name = label
	panel.mesh = builder.commit()
	panel.material_override = material
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)

func _add_quad(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	for point in [a, b, c, a, c, d]:
		builder.set_color(color)
		builder.add_vertex(point)

func _box(
	label: String,
	position_value: Vector3,
	size: Vector3,
	material: Material,
	parent: Node3D = null
) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = label
	mesh_instance.position = position_value
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	(self if parent == null else parent).add_child(mesh_instance)
	return mesh_instance

func _set_body_color(color: Color) -> void:
	for material in _paint_materials:
		material.albedo_color = color

func _material(color: Color, roughness: float, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.emission_enabled = emission > 0.0
	material.emission = color
	material.emission_energy_multiplier = emission
	if color == _paint:
		material.set_meta("vehicle_paint", true)
		_paint_materials.append(material)
	return material
