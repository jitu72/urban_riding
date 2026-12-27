extends SceneTree

var _vehicle: VehicleController
var _camera: VehicleCamera
var _csv: FileAccess
var _sample_file := "user://vehicle_physics_after.csv"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var duration_scale := 0.05 if OS.get_cmdline_user_args().has("--quick") else 1.0
	for argument in OS.get_cmdline_user_args():
		if argument != "--quick":
			_sample_file = "user://" + argument
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var world := scene.get_node("PortAsterWorld") as WorldGenerator
	_vehicle = scene.get_node("AsterC100") as VehicleController
	_camera = scene.get_node("DrivingCamera") as VehicleCamera
	world.set_conditions(12.0, "CLEAR")
	scene.call("_begin_drive")
	_vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	_vehicle.contact_monitor = true
	_vehicle.max_contacts_reported = 16
	_vehicle.set_physics_diagnostics_enabled(true)
	await physics_frame
	await physics_frame

	_camera.camera_mode = 3
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	if not _capture_baseline_cockpit():
		quit(1)
		return
	_camera.camera_mode = 0

	_csv = FileAccess.open(_sample_file, FileAccess.WRITE)
	if _csv == null:
		push_error("Could not create diagnostic CSV: %s" % error_string(FileAccess.get_open_error()))
		quit(1)
		return
	_csv.store_csv_line(_headers())

	await _run_phase("stationary_idle", 60.0 * duration_scale, 0.0, 0.0, 0.0, 0.0)
	await _run_speed_phase("low_speed_20", 20.0, 12.0 * duration_scale, 0.0)
	await _run_speed_phase("normal_speed_60", 60.0, 15.0 * duration_scale, 0.0)
	await _run_phase("service_braking", 2.5 * duration_scale, 0.0, 1.0, 0.0, 0.0)
	await _run_phase("reverse", 6.0 * duration_scale, 0.0, 1.0, 0.0, 0.0)
	await _reset_diagnostic_vehicle()
	await _run_speed_phase("high_speed_120", 120.0, 14.0 * duration_scale, 0.0)
	await _reset_diagnostic_vehicle()
	await _run_speed_phase("turning_left_20", 20.0, 8.0 * duration_scale, 0.025)
	await _reset_diagnostic_vehicle()
	await _run_speed_phase("turning_right_20", 20.0, 8.0 * duration_scale, -0.025)
	_csv.flush()
	print("Saved physics measurements: %s" % ProjectSettings.globalize_path(_sample_file))
	print("Physics measurement phases completed.")
	_csv.close()
	quit(0)

func _run_phase(
	phase: String,
	duration: float,
	throttle: float,
	brake: float,
	steering: float,
	handbrake: float
) -> void:
	_vehicle.set_test_controls(throttle, brake, steering, handbrake > 0.5)
	await _sample_phase(phase, duration)

func _run_speed_phase(phase: String, target_speed_kmh: float, duration: float, steering: float) -> void:
	var steps := int(duration * float(Engine.physics_ticks_per_second))
	var elapsed := 0.0
	var initial_y := _vehicle.global_position.y
	var min_y := initial_y
	var max_y := initial_y
	var max_vertical_speed := 0.0
	var max_angular_speed := 0.0
	var max_contacts := 0
	var min_speed := INF
	var max_speed := 0.0
	for _step in range(steps):
		var current_speed := absf(_vehicle._signed_speed()) * 3.6
		min_speed = minf(min_speed, current_speed)
		max_speed = maxf(max_speed, current_speed)
		var throttle := clampf((target_speed_kmh - current_speed) * 0.14, 0.0, 1.0)
		_vehicle.set_test_controls(throttle, 0.0, steering, false)
		await physics_frame
		elapsed += 1.0 / float(Engine.physics_ticks_per_second)
		_record_sample(phase, elapsed)
		min_y = minf(min_y, _vehicle.global_position.y)
		max_y = maxf(max_y, _vehicle.global_position.y)
		max_vertical_speed = maxf(max_vertical_speed, absf(_vehicle.linear_velocity.y))
		max_angular_speed = maxf(max_angular_speed, _vehicle.angular_velocity.length())
		max_contacts = maxi(max_contacts, _vehicle.get_colliding_bodies().size())
	_print_phase_summary(phase, max_y - min_y, max_vertical_speed, max_angular_speed, max_contacts)
	print("%s actual speed range %.1f-%.1f km/h (target %.1f)." % [phase, min_speed, max_speed, target_speed_kmh])

func _reset_diagnostic_vehicle() -> void:
	_vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	_vehicle.reset_to_safe_position()
	for _step in range(2 * Engine.physics_ticks_per_second):
		await physics_frame

func _sample_phase(phase: String, duration: float) -> void:
	var steps := int(duration * float(Engine.physics_ticks_per_second))
	var elapsed := 0.0
	var initial_y := _vehicle.global_position.y
	var min_y := initial_y
	var max_y := initial_y
	var max_vertical_speed := 0.0
	var max_angular_speed := 0.0
	var max_contacts := 0
	for _step in range(steps):
		await physics_frame
		elapsed += 1.0 / float(Engine.physics_ticks_per_second)
		_record_sample(phase, elapsed)
		min_y = minf(min_y, _vehicle.global_position.y)
		max_y = maxf(max_y, _vehicle.global_position.y)
		max_vertical_speed = maxf(max_vertical_speed, absf(_vehicle.linear_velocity.y))
		max_angular_speed = maxf(max_angular_speed, _vehicle.angular_velocity.length())
		max_contacts = maxi(max_contacts, _vehicle.get_colliding_bodies().size())
	_print_phase_summary(phase, max_y - min_y, max_vertical_speed, max_angular_speed, max_contacts)

func _record_sample(phase: String, elapsed: float) -> void:
	var values := PackedStringArray([
		phase,
		"%.4f" % elapsed,
		"%.5f" % Engine.get_physics_frames(),
		"%.5f" % (1.0 / float(Engine.physics_ticks_per_second)),
	])
	var position := _vehicle.global_position
	var velocity := _vehicle.linear_velocity
	var angular_velocity := _vehicle.angular_velocity
	var rotation := _vehicle.global_rotation
	values.append_array(PackedStringArray([
		"%.5f" % position.x, "%.5f" % position.y, "%.5f" % position.z,
		"%.5f" % velocity.x, "%.5f" % velocity.y, "%.5f" % velocity.z,
		"%.5f" % angular_velocity.x, "%.5f" % angular_velocity.y, "%.5f" % angular_velocity.z,
		"%.5f" % rad_to_deg(rotation.x), "%.5f" % rad_to_deg(rotation.z),
		"%.5f" % (_vehicle._signed_speed() * 3.6),
		str(_vehicle.grounded_wheel_count),
		str(_vehicle.get_colliding_bodies().size()),
		"%.3f" % _vehicle._applied_engine_force,
		"%.3f" % _vehicle._applied_service_brake_force,
		"%.3f" % _vehicle._applied_handbrake_force,
		";".join(_vehicle.suspension_surface_names),
		";".join(_colliding_body_names()),
	]))
	for value in _vehicle.suspension_compressions:
		values.append("%.5f" % value)
	for value in _vehicle.suspension_forces:
		values.append("%.3f" % value)
	for normal in _vehicle.suspension_normals:
		values.append_array(PackedStringArray([
			"%.4f" % normal.x, "%.4f" % normal.y, "%.4f" % normal.z,
		]))
	_csv.store_csv_line(values)

func _colliding_body_names() -> PackedStringArray:
	var names := PackedStringArray()
	for body in _vehicle.get_colliding_bodies():
		names.append(body.name)
	return names

func _headers() -> PackedStringArray:
	var columns := PackedStringArray([
		"phase", "elapsed_s", "physics_frame", "delta_s",
		"position_x", "position_y", "position_z",
		"velocity_x", "velocity_y", "velocity_z",
		"angular_x", "angular_y", "angular_z", "pitch_deg", "roll_deg",
		"signed_speed_kmh", "grounded_wheels", "active_contacts",
		"engine_force_n", "service_brake_force_n", "handbrake_force_n",
		"suspension_surfaces", "colliding_bodies",
	])
	for wheel in ["fl", "fr", "rl", "rr"]:
		columns.append("compression_" + wheel)
	for wheel in ["fl", "fr", "rl", "rr"]:
		columns.append("suspension_force_" + wheel + "_n")
	for wheel in ["fl", "fr", "rl", "rr"]:
		for axis in ["x", "y", "z"]:
			columns.append("normal_" + wheel + "_" + axis)
	return columns

func _print_phase_summary(
	phase: String,
	height_range: float,
	max_vertical_speed: float,
	max_angular_speed: float,
	max_contacts: int
) -> void:
	print("%s: height range %.4f m, peak |vy| %.4f m/s, peak angular speed %.4f rad/s, max contacts %d" % [
		phase,
		height_range,
		max_vertical_speed,
		max_angular_speed,
		max_contacts,
	])

func _capture_baseline_cockpit() -> bool:
	var directory := ProjectSettings.globalize_path("res://artifacts/screenshots/vehicle_overhaul")
	DirAccess.make_dir_recursive_absolute(directory)
	if FileAccess.file_exists("res://artifacts/screenshots/vehicle_overhaul/00_baseline_cockpit.png"):
		return true
	var image := get_root().get_viewport().get_texture().get_image()
	var error := image.save_png(directory.path_join("00_baseline_cockpit.png"))
	if error != OK:
		push_error("Could not save pre-fix cockpit frame: %s" % error_string(error))
		return false
	print("Captured pre-fix cockpit frame (%dx%d)." % [image.get_width(), image.get_height()])
	return true
