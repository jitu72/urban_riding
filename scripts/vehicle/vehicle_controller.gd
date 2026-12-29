extends RigidBody3D
class_name VehicleController

signal telemetry_changed(speed_kmh: float, rpm: float, gear: String)

enum TransmissionState { FORWARD, BRAKING_TO_REVERSE, REVERSE, BRAKING_TO_FORWARD }

const WHEELBASE := 2.65
const TRACK_WIDTH := 1.62
const WHEEL_RADIUS := 0.34
const SUSPENSION_REST := 0.34
const MAX_STEER_ANGLE := 0.50
const GRAVITY_MPS2 := 9.8

@export var vehicle_name := "ASTER C100"
@export var mass_kg := 1120.0
@export var engine_force_n := 7200.0
@export var max_speed_kmh := 165.0
@export var reverse_max_speed_kmh := 35.0
@export var reverse_acceleration_factor := 0.58
@export var transmission_shift_delay := 0.16
@export var transmission_stop_threshold := 0.4
@export var suspension_frequency_hz := 1.8
@export_range(0.7, 0.9) var suspension_damping_ratio := 0.82
@export var anti_roll_stiffness_n_per_m := 2500.0
@export var service_brake_force_n := 9000.0
@export var tire_grip := 1.15
@export var paint_color := Color("587f78")

var steering_input := 0.0
var throttle_input := 0.0
var brake_input := 0.0
var handbrake_engaged := false
var headlights_enabled := true
var indicators := 0
var transmission_state := TransmissionState.FORWARD
var suspension_compressions := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var suspension_forces := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var suspension_spring_forces := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var suspension_damping_forces := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var suspension_normals := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var suspension_surface_names := PackedStringArray(["", "", "", ""])
var suspension_contact_points := PackedVector3Array()
var suspension_contacts := PackedByteArray([0, 0, 0, 0])
var grounded_wheel_count := 0
var _steering_angle := 0.0
var _wheel_rotation := 0.0
var _suspension_stiffness := 0.0
var _suspension_damping := 0.0
var _shift_elapsed := 0.0
var _applied_engine_force := 0.0
var _applied_service_brake_force := 0.0
var _applied_handbrake_force := 0.0
var _transmission_drive_input := 0.0
var _transmission_drive_direction := 0.0
var _pending_reset := false
var _pending_reset_transform := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.82, 0.0))
var _physics_diagnostics_enabled := false
var _physics_debug_enabled := false
var _physics_debug_mesh: ImmediateMesh
var _physics_debug_instance: MeshInstance3D
var _drive_test_enabled := false
var _test_elapsed := 0.0
var _test_input_override := false
var _test_throttle := 0.0
var _test_brake := 0.0
var _test_steering := 0.0
var _test_handbrake := false
var _telemetry_elapsed := 0.0
var _last_telemetry_gear := ""
var _player_input_enabled := true
var _visuals: VehicleVisuals

var _wheel_positions: Array[Vector3] = [
	Vector3(-TRACK_WIDTH * 0.5, -0.12, -WHEELBASE * 0.5),
	Vector3(TRACK_WIDTH * 0.5, -0.12, -WHEELBASE * 0.5),
	Vector3(-TRACK_WIDTH * 0.5, -0.12, WHEELBASE * 0.5),
	Vector3(TRACK_WIDTH * 0.5, -0.12, WHEELBASE * 0.5),
]

func _ready() -> void:
	mass = mass_kg
	var sprung_mass_per_wheel := mass_kg / float(_wheel_positions.size())
	var natural_frequency := TAU * suspension_frequency_hz
	_suspension_stiffness = sprung_mass_per_wheel * natural_frequency * natural_frequency
	_suspension_damping = 2.0 * suspension_damping_ratio * sqrt(_suspension_stiffness * sprung_mass_per_wheel)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.22, 0.12)
	suspension_contact_points.resize(_wheel_positions.size())
	linear_damp = 0.06
	angular_damp = 1.2
	continuous_cd = true
	collision_layer = 1
	collision_mask = 1
	can_sleep = false
	var chassis_collision := CollisionShape3D.new()
	chassis_collision.name = "ChassisCollision"
	var chassis_shape := BoxShape3D.new()
	chassis_shape.size = Vector3(1.78, 0.58, 4.05)
	chassis_collision.shape = chassis_shape
	chassis_collision.position = Vector3(0.0, 0.32, 0.0)
	add_child(chassis_collision)
	_visuals = VehicleVisuals.new()
	_visuals.name = "VehicleVisuals"
	add_child(_visuals)
	_visuals.configure(paint_color, headlights_enabled)

func _physics_process(delta: float) -> void:
	if _pending_reset:
		return
	if _drive_test_enabled:
		if _test_input_override:
			throttle_input = _test_throttle
			brake_input = _test_brake
			steering_input = _test_steering
			handbrake_engaged = _test_handbrake
		else:
			_test_elapsed += delta
			throttle_input = 1.0 if _test_elapsed < 7.0 else 0.0
			brake_input = 0.0
			steering_input = 0.0
			handbrake_engaged = false
	elif not _player_input_enabled:
		throttle_input = 0.0
		brake_input = 0.0
		steering_input = 0.0
		handbrake_engaged = false
	else:
		throttle_input = Input.get_action_strength("accelerate")
		brake_input = Input.get_action_strength("brake")
		steering_input = Input.get_axis("steer_left", "steer_right")
		handbrake_engaged = Input.is_action_pressed("handbrake")
		_update_utilities()
	_steering_angle = move_toward(
		_steering_angle,
		steering_input * MAX_STEER_ANGLE,
		delta * 2.8
	)
	_update_wheels(delta)
	_telemetry_elapsed += delta
	var signed_speed := _signed_speed()
	var speed := absf(signed_speed) * 3.6
	var rpm := 850.0 + minf(speed * 43.0, 6500.0)
	var gear := get_current_gear_label()
	if _telemetry_elapsed >= 0.1 or gear != _last_telemetry_gear:
		_telemetry_elapsed = fposmod(_telemetry_elapsed, 0.1)
		_last_telemetry_gear = gear
		_visuals.update_instruments(signed_speed * 3.6, rpm, gear)
		telemetry_changed.emit(speed, rpm, gear)

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _pending_reset:
		state.transform = _pending_reset_transform
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
		_pending_reset = false
		transmission_state = TransmissionState.FORWARD
		_shift_elapsed = 0.0
		return

	var basis := state.transform.basis.orthonormalized()
	var forward := -basis.z
	var speed_along := state.linear_velocity.dot(forward)
	var applied_brake := _update_transmission(state.step, speed_along)
	var drive_input := _transmission_drive_input
	var drive_direction := _transmission_drive_direction
	var speed_limit := max_speed_kmh / 3.6 if drive_direction >= 0.0 else reverse_max_speed_kmh / 3.6
	var directional_speed := maxf(speed_along * drive_direction, 0.0)
	var speed_limit_factor := clampf(1.0 - directional_speed / maxf(speed_limit, 0.1), 0.0, 1.0)
	var acceleration_scale := reverse_acceleration_factor if drive_direction < 0.0 else 1.0
	var drive_force := drive_input * drive_direction * engine_force_n * acceleration_scale * speed_limit_factor
	_applied_engine_force = drive_force
	_applied_service_brake_force = service_brake_force_n * applied_brake
	_applied_handbrake_force = 0.0
	var air_drag := -forward * speed_along * absf(speed_along) * 0.42
	var rolling := -forward * signf(speed_along) * mass_kg * GRAVITY_MPS2 * 0.012
	state.apply_central_force(air_drag + rolling)

	var space := state.get_space_state()
	var forward_speed_fraction := clampf(absf(speed_along) / maxf(max_speed_kmh / 3.6, 0.1), 0.0, 1.0)
	var steering := _steering_angle * lerpf(1.0, 0.42, forward_speed_fraction)
	var wheel_spin_speed := speed_along / WHEEL_RADIUS
	_wheel_rotation += wheel_spin_speed * state.step
	grounded_wheel_count = 0
	var wheel_offsets := PackedVector3Array()
	var wheel_normals := PackedVector3Array()
	var wheel_grounded := PackedByteArray()
	wheel_offsets.resize(_wheel_positions.size())
	wheel_normals.resize(_wheel_positions.size())
	wheel_grounded.resize(_wheel_positions.size())
	suspension_contacts.fill(0)
	suspension_forces.fill(0.0)
	suspension_spring_forces.fill(0.0)
	suspension_damping_forces.fill(0.0)
	suspension_normals.fill(Vector3.ZERO)
	if _physics_diagnostics_enabled:
		suspension_surface_names.fill("")
	var maximum_suspension_force := (mass_kg / float(_wheel_positions.size())) * GRAVITY_MPS2 * 3.0
	for index in range(_wheel_positions.size()):
		var local_anchor := _wheel_positions[index]
		var anchor := state.transform * local_anchor
		var ray_end := anchor + Vector3.DOWN * (SUSPENSION_REST + WHEEL_RADIUS + 0.08)
		var query := PhysicsRayQueryParameters3D.create(anchor, ray_end, 1)
		query.exclude = [get_rid()]
		query.collide_with_areas = false
		var hit := space.intersect_ray(query)
		suspension_compressions[index] = 0.0
		if hit.is_empty():
			continue

		var hit_position: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		var distance := anchor.distance_to(hit_position)
		var spring_length := clampf(distance - WHEEL_RADIUS, 0.0, SUSPENSION_REST)
		var compression := SUSPENSION_REST - spring_length
		suspension_compressions[index] = compression
		grounded_wheel_count += 1
		wheel_grounded[index] = 1
		suspension_contacts[index] = 1
		suspension_contact_points[index] = state.transform.affine_inverse() * hit_position
		var contact_offset := hit_position - state.transform.origin
		var point_velocity := state.get_velocity_at_local_position(contact_offset)
		var spring_force := compression * _suspension_stiffness
		var damping_force := -point_velocity.dot(normal) * _suspension_damping
		var suspension_load := spring_force + damping_force
		suspension_load = clampf(suspension_load, 0.0, maximum_suspension_force)
		suspension_spring_forces[index] = spring_force
		suspension_damping_forces[index] = damping_force
		suspension_forces[index] = suspension_load
		suspension_normals[index] = normal
		if _physics_diagnostics_enabled:
			var collider := hit["collider"] as Node3D
			suspension_surface_names[index] = str(collider.name) if is_instance_valid(collider) else "unknown"
		state.apply_force(normal * suspension_load, contact_offset)
		wheel_offsets[index] = contact_offset
		wheel_normals[index] = normal

		var is_front := index < 2
		var wheel_yaw := -steering if is_front else 0.0
		var wheel_forward := forward.rotated(Vector3.UP, wheel_yaw).normalized()
		var wheel_right := basis.x.rotated(Vector3.UP, wheel_yaw).normalized()
		var local_longitudinal := point_velocity.dot(wheel_forward)
		var drive_share := 0.5 if is_front else 0.0
		var force_forward := wheel_forward * (drive_force * drive_share)
		var braking_force := Vector3.ZERO
		if applied_brake > 0.02:
			var brake_motion_sign := signf(local_longitudinal)
			if absf(local_longitudinal) < 0.1:
				brake_motion_sign = signf(state.total_gravity.dot(wheel_forward))
			braking_force = -wheel_forward * brake_motion_sign * service_brake_force_n * applied_brake * 0.25
		elif handbrake_engaged and not is_front and absf(local_longitudinal) > 0.1:
			var handbrake_force := minf(absf(local_longitudinal) * mass_kg * 0.65, service_brake_force_n * 0.65)
			braking_force = -wheel_forward * signf(local_longitudinal) * handbrake_force * 0.5
			_applied_handbrake_force += handbrake_force * 0.5

		var grip := tire_grip
		if handbrake_engaged and not is_front:
			grip *= 0.46
		var lateral_speed := point_velocity.dot(wheel_right)
		var lateral_force_value := clampf(
			-lateral_speed * mass_kg * 1.2,
			-suspension_load * grip,
			suspension_load * grip
		)
		state.apply_force(
			force_forward + braking_force + wheel_right * lateral_force_value,
			contact_offset
		)

	for axle_start in [0, 2]:
		var left_index: int = axle_start
		var right_index: int = axle_start + 1
		if wheel_grounded[left_index] == 0 or wheel_grounded[right_index] == 0:
			continue
		var anti_roll_force := clampf(
			(suspension_compressions[left_index] - suspension_compressions[right_index]) * anti_roll_stiffness_n_per_m,
			-maximum_suspension_force * 0.35,
			maximum_suspension_force * 0.35
		)
		state.apply_force(wheel_normals[left_index] * anti_roll_force, wheel_offsets[left_index])
		state.apply_force(-wheel_normals[right_index] * anti_roll_force, wheel_offsets[right_index])

	var turn_stability := 1.0 + forward_speed_fraction * 0.6
	state.apply_torque(-state.angular_velocity * Vector3(420.0, 90.0, 460.0) * turn_stability)
	_visuals.set_reverse_lights(transmission_state == TransmissionState.REVERSE)
	if _physics_debug_enabled:
		_update_physics_debug_mesh()

func _update_wheels(delta: float) -> void:
	_visuals.update_wheels(_steering_angle, _wheel_rotation, linear_velocity.length(), handbrake_engaged, suspension_compressions)

func _update_transmission(delta: float, signed_speed: float) -> float:
	_transmission_drive_input = 0.0
	_transmission_drive_direction = 0.0
	var forward_request := clampf(throttle_input, 0.0, 1.0)
	var reverse_request := clampf(brake_input, 0.0, 1.0)
	if forward_request > 0.05 and reverse_request > 0.05:
		if transmission_state == TransmissionState.BRAKING_TO_REVERSE:
			transmission_state = TransmissionState.FORWARD
		elif transmission_state == TransmissionState.BRAKING_TO_FORWARD:
			transmission_state = TransmissionState.REVERSE
		_shift_elapsed = 0.0
		return 0.0

	var requested_direction := 0.0
	var requested_strength := 0.0
	if forward_request > 0.05:
		requested_direction = 1.0
		requested_strength = forward_request
	elif reverse_request > 0.05:
		requested_direction = -1.0
		requested_strength = reverse_request

	if is_zero_approx(requested_direction):
		if transmission_state == TransmissionState.BRAKING_TO_REVERSE:
			transmission_state = TransmissionState.FORWARD
		elif transmission_state == TransmissionState.BRAKING_TO_FORWARD:
			transmission_state = TransmissionState.REVERSE
		_shift_elapsed = 0.0
		return 0.0

	var current_direction := -1.0 if transmission_state in [TransmissionState.REVERSE, TransmissionState.BRAKING_TO_FORWARD] else 1.0
	if requested_direction == current_direction:
		transmission_state = TransmissionState.FORWARD if current_direction > 0.0 else TransmissionState.REVERSE
		_shift_elapsed = 0.0
		_transmission_drive_input = requested_strength
		_transmission_drive_direction = current_direction
		return 0.0

	var target_state := TransmissionState.BRAKING_TO_REVERSE if requested_direction < 0.0 else TransmissionState.BRAKING_TO_FORWARD
	if transmission_state != target_state:
		transmission_state = target_state
		_shift_elapsed = 0.0

	var speed_along_request := signed_speed * requested_direction
	var moving_against_request := speed_along_request < -transmission_stop_threshold
	var stopped := absf(signed_speed) <= transmission_stop_threshold
	if moving_against_request:
		_shift_elapsed = 0.0
	else:
		_shift_elapsed += delta
		if _shift_elapsed >= transmission_shift_delay:
			transmission_state = TransmissionState.REVERSE if requested_direction < 0.0 else TransmissionState.FORWARD
			_shift_elapsed = 0.0
			_transmission_drive_input = requested_strength
			_transmission_drive_direction = requested_direction
			return 0.0
	return 1.0 if moving_against_request or stopped else 0.0

func get_transmission_state_name() -> String:
	match transmission_state:
		TransmissionState.BRAKING_TO_REVERSE:
			return "BRAKING_TO_REVERSE"
		TransmissionState.REVERSE:
			return "REVERSE"
		TransmissionState.BRAKING_TO_FORWARD:
			return "BRAKING_TO_FORWARD"
		_:
			return "FORWARD"

func get_current_gear_label() -> String:
	if transmission_state == TransmissionState.REVERSE:
		return "R"
	var speed_kmh := absf(_signed_speed()) * 3.6
	return "1" if speed_kmh < 35.0 else ("2" if speed_kmh < 75.0 else ("3" if speed_kmh < 125.0 else "4"))

func get_vehicle_debug_stats() -> String:
	var compression_values := PackedStringArray()
	for compression in suspension_compressions:
		compression_values.append("%.2f" % compression)
	var speed_kmh := absf(_signed_speed()) * 3.6
	var rpm := 850.0 + minf(speed_kmh * 43.0, 6500.0)
	return "SIGNED SPEED  %.1f m/s\nTRANSMISSION  %s\nGEAR          %s  /  %04d RPM\nENGINE FORCE  %.0f N\nSERVICE BRAKE %.0f N\nHANDBRAKE     %.0f N\nVERTICAL SPEED %.2f m/s\nGROUNDED WHEELS %d/4\nSUSPENSION     %s" % [
		_signed_speed(),
		get_transmission_state_name(),
		get_current_gear_label(),
		roundi(rpm),
		_applied_engine_force,
		_applied_service_brake_force,
		_applied_handbrake_force,
		linear_velocity.y,
		grounded_wheel_count,
		" / ".join(compression_values),
	]

func set_debug_visualization(enabled: bool) -> void:
	_physics_debug_enabled = enabled
	if enabled and not is_instance_valid(_physics_debug_instance):
		var line_material := StandardMaterial3D.new()
		line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		line_material.albedo_color = Color("e6cc45")
		_physics_debug_mesh = ImmediateMesh.new()
		_physics_debug_instance = MeshInstance3D.new()
		_physics_debug_instance.name = "VehiclePhysicsDebugGeometry"
		_physics_debug_instance.mesh = _physics_debug_mesh
		_physics_debug_instance.material_override = line_material
		_physics_debug_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_physics_debug_instance)
	if is_instance_valid(_physics_debug_instance):
		_physics_debug_instance.visible = enabled

func set_physics_diagnostics_enabled(enabled: bool) -> void:
	_physics_diagnostics_enabled = enabled

func set_player_input_enabled(enabled: bool) -> void:
	_player_input_enabled = enabled
	if not enabled:
		throttle_input = 0.0
		brake_input = 0.0
		steering_input = 0.0
		handbrake_engaged = false

func _update_physics_debug_mesh() -> void:
	_physics_debug_mesh.surface_clear()
	_physics_debug_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for index in range(_wheel_positions.size()):
		var anchor: Vector3 = _wheel_positions[index]
		var travel_end := anchor + Vector3.DOWN * (SUSPENSION_REST + WHEEL_RADIUS + 0.08)
		_add_vehicle_debug_line(anchor, travel_end, Color("f5a640"))
		if suspension_contacts[index] != 0:
			var contact: Vector3 = suspension_contact_points[index]
			_add_vehicle_debug_line(anchor, contact, Color("45e6a3"))
			_add_vehicle_debug_line(contact + Vector3.LEFT * 0.16, contact + Vector3.RIGHT * 0.16, Color("45e6a3"))
			_add_vehicle_debug_line(contact + Vector3.FORWARD * 0.16, contact + Vector3.BACK * 0.16, Color("45e6a3"))
		else:
			_add_vehicle_debug_line(anchor, travel_end, Color("ea5353"))
	var center := center_of_mass
	_add_vehicle_debug_line(center + Vector3.LEFT * 0.32, center + Vector3.RIGHT * 0.32, Color("f04fbe"))
	_add_vehicle_debug_line(center + Vector3.UP * 0.32, center + Vector3.DOWN * 0.32, Color("f04fbe"))
	_add_vehicle_debug_line(center + Vector3.FORWARD * 0.32, center + Vector3.BACK * 0.32, Color("f04fbe"))
	_physics_debug_mesh.surface_end()

func _add_vehicle_debug_line(start: Vector3, finish: Vector3, color: Color) -> void:
	_physics_debug_mesh.surface_set_color(color)
	_physics_debug_mesh.surface_add_vertex(start)
	_physics_debug_mesh.surface_add_vertex(finish)

func _update_utilities() -> void:
	if Input.is_action_just_pressed("camera_next"):
		get_tree().call_group("vehicle_camera", "cycle_camera")
	if Input.is_action_just_pressed("headlights"):
		headlights_enabled = not headlights_enabled
		_visuals.set_headlights(headlights_enabled)
	if Input.is_action_just_pressed("indicator_left"):
		indicators = 1 if indicators != 1 else 0
	if Input.is_action_just_pressed("indicator_right"):
		indicators = 2 if indicators != 2 else 0
	if Input.is_action_just_pressed("hazards"):
		indicators = 3 if indicators != 3 else 0
	if Input.is_action_just_pressed("reset_vehicle"):
		reset_to_safe_position()
	if Input.is_action_just_pressed("camera_look_behind"):
		get_tree().call_group("vehicle_camera", "look_behind", 1.2)

func _signed_speed() -> float:
	return linear_velocity.dot(-global_transform.basis.z)

func reset_to_safe_position() -> void:
	var world := get_tree().get_first_node_in_group("active_map_world") as MapWorld if is_inside_tree() else null
	var spawn_transform := (
		world.get_safe_vehicle_spawn_transform(global_position, global_rotation.y)
		if world != null
		else Transform3D(Basis.IDENTITY, Vector3(0.0, 0.82, 0.0))
	)
	reset_to_transform(spawn_transform)

func reset_to_transform(spawn_transform: Transform3D) -> void:
	_pending_reset_transform = spawn_transform
	if freeze:
		transmission_state = TransmissionState.FORWARD
		_shift_elapsed = 0.0
		_pending_reset = false
		global_transform = spawn_transform
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		return
	if is_inside_tree():
		_pending_reset = true
	else:
		global_transform = spawn_transform
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO

func set_paint(color: Color) -> void:
	paint_color = color
	if is_instance_valid(_visuals):
		_visuals.set_paint(color)

func begin_drive_test() -> void:
	_drive_test_enabled = true
	_test_elapsed = 0.0
	_test_input_override = false

func set_test_controls(throttle: float, brake: float, steering: float, handbrake: bool) -> void:
	_drive_test_enabled = true
	_test_input_override = true
	_test_throttle = clampf(throttle, 0.0, 1.0)
	_test_brake = clampf(brake, 0.0, 1.0)
	_test_steering = clampf(steering, -1.0, 1.0)
	_test_handbrake = handbrake
