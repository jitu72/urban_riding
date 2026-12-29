extends Node3D
class_name VehicleCamera

@export var follow_target: VehicleController

@export var automatic_recenter := true
@export_range(0.0, 5.0, 0.1) var recenter_delay := 1.4
@export_range(0.1, 10.0, 0.1) var recenter_speed := 3.8
@export_range(30.0, 160.0, 1.0) var cockpit_yaw_limit_degrees := 100.0
@export_range(-60.0, 0.0, 1.0) var minimum_pitch_degrees := -30.0
@export_range(0.0, 30.0, 1.0) var maximum_pitch_degrees := 5.0

var camera_mode := 0
var camera_shake := true
var sensitivity := 0.12
var distance := 10.0
var _yaw := 0.0
var _pitch := -8.0
var _look_back_timer := 0.0
var _reverse_camera := false
var _camera_initialized := false
var _last_forward_speed := 0.0
var _camera_idle_time := 0.0
var _camera: Camera3D
var _spring_arm: SpringArm3D

func _ready() -> void:
	add_to_group("vehicle_camera")
	_spring_arm = SpringArm3D.new()
	_spring_arm.name = "CameraSpring"
	_spring_arm.spring_length = distance
	_spring_arm.margin = 0.22
	_spring_arm.collision_mask = 1
	add_child(_spring_arm)
	_camera = Camera3D.new()
	_camera.name = "PlayerCamera"
	_camera.current = true
	_camera.fov = 68.0
	_spring_arm.add_child(_camera)

func _process(delta: float) -> void:
	if not is_instance_valid(follow_target):
		return
	_look_back_timer = maxf(0.0, _look_back_timer - delta)
	_update_recenter(delta)
	var follow_transform := follow_target.get_global_transform_interpolated()
	var forward := -follow_transform.basis.z
	var vehicle_yaw := atan2(-forward.x, -forward.z)
	var signed_speed := follow_target.linear_velocity.dot(-follow_target.global_transform.basis.z)
	if signed_speed < -1.7:
		_reverse_camera = true
	elif signed_speed > 1.7:
		_reverse_camera = false
	if camera_mode <= 1:
		var yaw_target := vehicle_yaw + _yaw + (PI if _reverse_camera else 0.0)
		var pitch_target := deg_to_rad(_pitch)
		var orbit_basis := Basis(Vector3.UP, yaw_target) * Basis(Vector3.RIGHT, pitch_target)
		var target_position := follow_transform.origin + Vector3.UP * 1.40
		var longitudinal_acceleration := (signed_speed - _last_forward_speed) / maxf(delta, 0.0001)
		var shake_amount := clampf(absf(longitudinal_acceleration) * 0.0014, 0.0, 0.035) if camera_shake else 0.0
		var shake_clock := float(Time.get_ticks_msec()) * 0.019
		target_position += orbit_basis.x * sin(shake_clock) * shake_amount
		target_position += Vector3.UP * cos(shake_clock * 0.71) * shake_amount * 0.45
		if _camera_initialized:
			var follow_weight := 1.0 - exp(-delta * 5.5)
			global_position = global_position.lerp(target_position, follow_weight)
			global_basis = global_basis.slerp(orbit_basis, follow_weight)
		else:
			global_position = target_position
			global_basis = orbit_basis
			_camera_initialized = true
		_spring_arm.spring_length = 6.4 if camera_mode == 0 else distance
		_camera.fov = lerpf(68.0, 78.0, clampf(follow_target.linear_velocity.length() / 48.0, 0.0, 1.0))
	elif camera_mode == 2:
		global_position = follow_transform * Vector3(0.0, 0.95, -0.45)
		look_at(global_position + forward * 30.0, Vector3.UP)
		_spring_arm.spring_length = 0.0
		_camera.fov = 72.0
	else:
		var eye_anchor := follow_target.get_node_or_null("VehicleVisuals/DriverEye") as Marker3D
		var eye_offset := eye_anchor.position if is_instance_valid(eye_anchor) else Vector3(0.0, 1.05, 0.18)
		global_position = follow_transform * eye_offset
		var cockpit_basis := follow_transform.basis * Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, deg_to_rad(_pitch + 5.0))
		var cockpit_direction := -forward if _reverse_camera else -cockpit_basis.z
		look_at(global_position + cockpit_direction * 30.0, Vector3.UP)
		_spring_arm.spring_length = 0.0
		_camera.fov = 76.0
	if _look_back_timer > 0.0:
		look_at(global_position - forward * 30.0, Vector3.UP)
	_last_forward_speed = signed_speed

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and camera_mode in [0, 1, 3]:
		var yaw_limit := deg_to_rad(cockpit_yaw_limit_degrees) if camera_mode == 3 else PI
		_yaw = clampf(_yaw - event.relative.x * sensitivity * 0.003, -yaw_limit, yaw_limit)
		_pitch = clampf(
			_pitch - event.relative.y * sensitivity * 0.12,
			minimum_pitch_degrees,
			maximum_pitch_degrees
		)
		_camera_idle_time = 0.0

func _update_recenter(delta: float) -> void:
	if not automatic_recenter:
		return
	_camera_idle_time += delta
	if _camera_idle_time < recenter_delay:
		return
	var smoothing := 1.0 - exp(-recenter_speed * delta)
	_yaw = lerp_angle(_yaw, 0.0, smoothing)
	_pitch = lerpf(_pitch, -8.0, smoothing)

func cycle_camera() -> void:
	camera_mode = (camera_mode + 1) % 4
	if camera_mode == 3:
		var yaw_limit := deg_to_rad(cockpit_yaw_limit_degrees)
		_yaw = clampf(_yaw, -yaw_limit, yaw_limit)

func look_behind(duration: float) -> void:
	_look_back_timer = duration

func reset_orbit() -> void:
	_camera_initialized = false
	_last_forward_speed = 0.0
	_yaw = 0.0
	_pitch = -8.0
	_camera_idle_time = recenter_delay
	_look_back_timer = 0.0
	_reverse_camera = false
