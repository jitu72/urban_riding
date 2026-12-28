extends SceneTree

const PhysicsTestTrackScript = preload("res://tests/fixtures/physics_test_track.gd")
const STABILITY_TEST_SECONDS := 30

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var run_long_settle := not OS.get_cmdline_user_args().has("--quick")
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var vehicle := scene.get_node("AsterC100") as VehicleController
	var hud := scene.get_node("DrivingHud") as DrivingHud
	var camera := scene.get_node("DrivingCamera") as VehicleCamera
	scene.call("_begin_drive")
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	vehicle.reset_to_safe_position()
	await physics_frame
	await physics_frame

	if run_long_settle:
		var settled_min_y := INF
		var settled_max_y := -INF
		var settled_max_vertical_speed := 0.0
		for step in range(STABILITY_TEST_SECONDS * Engine.physics_ticks_per_second):
			await physics_frame
			if step >= (STABILITY_TEST_SECONDS - 5) * Engine.physics_ticks_per_second:
				settled_min_y = minf(settled_min_y, vehicle.global_position.y)
				settled_max_y = maxf(settled_max_y, vehicle.global_position.y)
				settled_max_vertical_speed = maxf(settled_max_vertical_speed, absf(vehicle.linear_velocity.y))
		if not _expect(
			settled_max_y - settled_min_y < 0.08 and settled_max_vertical_speed < 0.3,
			"Suspension oscillation must decay and remain settled for the final 5 seconds."
		):
			return
		print("PASS: 30-second stationary settling; final height range %.3f m, peak vertical speed %.3f m/s." % [
			settled_max_y - settled_min_y,
			settled_max_vertical_speed,
		])

	vehicle.reset_to_safe_position()
	await physics_frame
	vehicle.set_test_controls(0.0, 1.0, 0.0, false)
	await create_timer(0.06).timeout
	if not _expect(
		vehicle.get_transmission_state_name() == "BRAKING_TO_REVERSE" and is_zero_approx(vehicle._applied_engine_force),
		"Reverse selection must pass through a no-drive brake/shift state."
	):
		return
	await create_timer(0.5).timeout
	if not _expect(vehicle.get_transmission_state_name() == "REVERSE", "Stationary S input must select reverse."):
		return
	if not _expect(vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) < -0.5, "S input must move the vehicle backward."):
		return
	if not _expect(hud._gear_label.text == "GEAR  R", "HUD must display R when reverse is engaged."):
		return
	var visuals := vehicle.get_node("VehicleVisuals") as VehicleVisuals
	var reverse_lamps := visuals._reverse_lights
	if not _expect(
		reverse_lamps.size() == 2 and reverse_lamps[0].visible and reverse_lamps[1].visible,
		"Reverse lamps must illuminate only while reverse is engaged."
	):
		return
	await create_timer(5.5).timeout
	var reverse_speed := vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z)
	if not _expect(reverse_speed >= -vehicle.reverse_max_speed_kmh / 3.6 - 0.8, "Reverse speed must respect its configured limit."):
		return
	await process_frame
	if not _expect(camera._reverse_camera, "Camera must face behind the vehicle while reversing."):
		return
	print("PASS: reverse from rest, HUD/lamps/camera, and reverse speed limit (%.1f km/h)." % (absf(reverse_speed) * 3.6))

	vehicle.set_test_controls(1.0, 0.0, 0.0, false)
	await physics_frame
	await physics_frame
	if not _expect(vehicle.get_transmission_state_name() == "BRAKING_TO_FORWARD", "W input while reversing must brake before shifting forward."):
		return
	if not _expect(
		is_zero_approx(vehicle._applied_engine_force) and vehicle._applied_service_brake_force > 0.0,
		"Forward shift while reversing must apply service brakes without engine force."
	):
		return
	var forward_timeout := 0.0
	while vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) <= 0.5 and forward_timeout < 6.0:
		await physics_frame
		forward_timeout += 1.0 / float(Engine.physics_ticks_per_second)
	if not _expect(
		vehicle.get_transmission_state_name() == "FORWARD" and vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) > 0.5,
		"W input must brake reverse motion, then drive forward."
	):
		return
	print("PASS: forward/reverse direction change brakes before applying drive force.")

	vehicle.set_test_controls(0.0, 1.0, 0.0, false)
	await create_timer(0.08).timeout
	if not _expect(
		vehicle.get_transmission_state_name() == "BRAKING_TO_REVERSE" and is_zero_approx(vehicle._applied_engine_force),
		"S input while moving forward must brake before reverse torque."
	):
		return
	var reverse_timeout := 0.0
	while vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) >= -0.5 and reverse_timeout < 6.0:
		await physics_frame
		reverse_timeout += 1.0 / float(Engine.physics_ticks_per_second)
	if not _expect(vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) < -0.5, "S must reverse after braking from forward motion."):
		return

	vehicle.set_test_controls(1.0, 1.0, 0.0, false)
	await physics_frame
	await physics_frame
	if not _expect(
		is_zero_approx(vehicle._applied_engine_force) and is_zero_approx(vehicle._applied_service_brake_force),
		"Simultaneous direction inputs must never apply conflicting engine/brake forces."
	):
		return
	vehicle.reset_to_safe_position()
	await physics_frame
	if not _expect(
		vehicle.get_transmission_state_name() == "FORWARD" and vehicle.linear_velocity.length() < 0.1,
		"Vehicle reset must clear reverse gear and accumulated velocity."
	):
		return
	print("PASS: braking from forward to reverse, conflict handling, and reset.")

	var physics_track: Node3D = PhysicsTestTrackScript.new()
	physics_track.position = Vector3(700.0, 0.0, 0.0)
	scene.add_child(physics_track)
	await physics_frame
	var hill_start: Vector3 = physics_track.road_points[11]
	var hill_finish: Vector3 = physics_track.road_points[12]
	var uphill_direction := (hill_finish - hill_start).normalized()
	var hill_position := physics_track.to_global(hill_start.lerp(hill_finish, 0.28)) + Vector3.UP * 0.745
	var uphill_transform := Transform3D(Basis(Vector3.UP, PI), hill_position)
	vehicle.freeze = true
	PhysicsServer3D.body_set_state(
		vehicle.get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM,
		uphill_transform
	)
	vehicle.global_transform = uphill_transform
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.freeze = false
	var ramp_start_progress := vehicle.global_position.dot(uphill_direction)
	vehicle.set_test_controls(0.0, 1.0, 0.0, false)
	await create_timer(2.0).timeout
	var ramp_signed_speed := vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z)
	if not _expect(
		ramp_signed_speed < -0.5 and vehicle.global_position.dot(uphill_direction) > ramp_start_progress + 0.5,
		"Reverse must propel the vehicle uphill on the controlled test track."
	):
		return
	print("PASS: reverse uphill on the controlled physics track (%.1f km/h)." % (absf(ramp_signed_speed) * 3.6))

	vehicle.reset_to_safe_position()
	await physics_frame
	await physics_frame
	var bump_body := StaticBody3D.new()
	bump_body.position = Vector3(0.0, 0.08, -20.0)
	var bump_collision := CollisionShape3D.new()
	var bump_shape := BoxShape3D.new()
	bump_shape.size = Vector3(8.0, 0.12, 1.0)
	bump_collision.shape = bump_shape
	bump_body.add_child(bump_collision)
	scene.add_child(bump_body)
	vehicle.global_position = Vector3(0.0, 0.82, 8.0)
	vehicle.global_rotation = Vector3.ZERO
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.set_test_controls(0.45, 0.0, 0.0, false)
	var bump_peak_height := vehicle.global_position.y
	var bump_peak_vertical_speed := 0.0
	for _step in range(4 * Engine.physics_ticks_per_second):
		await physics_frame
		bump_peak_height = maxf(bump_peak_height, vehicle.global_position.y)
		bump_peak_vertical_speed = maxf(bump_peak_vertical_speed, absf(vehicle.linear_velocity.y))
	if not _expect(
		bump_peak_height < 1.8 and bump_peak_vertical_speed < 4.0,
		"Vehicle must cross a controlled road bump without an unstable launch."
	):
		return
	vehicle.set_test_controls(0.0, 0.0, 1.0, false)
	await create_timer(0.8).timeout
	vehicle.set_test_controls(0.25, 0.0, 0.35, false)
	await create_timer(1.0).timeout
	if not _expect(
		vehicle.global_position.y < 2.0 and vehicle.angular_velocity.length() < 2.5,
		"Acceleration, braking, bump crossing, and cornering must remain controllable."
	):
		return
	print("PASS: controlled bump and acceleration/braking/cornering stability; peak height %.2f m, peak vertical speed %.2f m/s." % [
		bump_peak_height,
		bump_peak_vertical_speed,
	])
	quit(0)

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	quit(1)
	return false
