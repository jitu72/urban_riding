extends SceneTree

const PhysicsTestTrackScript = preload("res://tests/fixtures/physics_test_track.gd")
const TEST_SECONDS := 8.0
const HEIGHT_RANGE_LIMIT := 0.08
const ANGULAR_SPEED_LIMIT := 0.5

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var track: Node3D = PhysicsTestTrackScript.new()
	root.add_child(track)
	await physics_frame
	var fixture_vehicle := VehicleController.new()
	root.add_child(fixture_vehicle)
	fixture_vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	var fixture_start_position := Vector3(0.0, track.sample_surface_height(Vector3(0.0, 0.0, -160.0)) + 0.745, -160.0)
	var fixture_start := Transform3D(Basis.IDENTITY, fixture_start_position)
	_place_vehicle(fixture_vehicle, fixture_start, Vector3.ZERO)
	for _step in range(Engine.physics_ticks_per_second):
		await physics_frame
	fixture_vehicle.linear_velocity = Vector3(0.0, 0.0, -16.7)
	await physics_frame

	var fixture_result := await _measure_track_run(fixture_vehicle, track, TEST_SECONDS)
	if not _assert_stable("controlled incline/decline/ramp/seam", fixture_result):
		return
	print("PASS: controlled track over %.1f s; height range %.4f m, peak angular speed %.4f rad/s, minimum grounded wheels %d/4." % [
		TEST_SECONDS,
		fixture_result["height_range"],
		fixture_result["peak_angular_speed"],
		fixture_result["minimum_grounded_wheels"],
	])

	fixture_vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	var bump_start := Transform3D(
		Basis.IDENTITY,
		Vector3(0.0, track.sample_surface_height(Vector3(0.0, 0.0, -823.0)) + 0.745, -823.0)
	)
	_place_vehicle(fixture_vehicle, bump_start, Vector3.ZERO)
	for _step in range(Engine.physics_ticks_per_second):
		await physics_frame
	fixture_vehicle.linear_velocity = Vector3(0.0, 0.0, -12.0)
	await physics_frame
	var bump_result := await _measure_track_run(fixture_vehicle, track, 3.0)
	if not _assert_stable("controlled suspension bump", bump_result):
		return
	if not _expect(float(bump_result["peak_vertical_speed"]) < 4.0, "The controlled bump must not launch the vehicle."):
		return
	print("PASS: controlled bump; peak vertical speed %.3f m/s." % bump_result["peak_vertical_speed"])
	fixture_vehicle.queue_free()
	track.queue_free()
	await process_frame

	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	var world := game.get_node("PortAsterWorld") as WorldGenerator
	var vehicle := game.get_node("AsterC100") as VehicleController
	var named_segments: Array[Dictionary] = []
	for segment in world.road_segments:
		if String(segment["name"]) == "Port Aster Link":
			named_segments.append(segment)
	if not _expect(not named_segments.is_empty(), "A current generated Port Aster Link route must exist."):
		return
	game.call("_begin_drive")
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	var first_segment: Dictionary = named_segments[0]
	var start: Vector3 = first_segment["start"]
	var finish: Vector3 = first_segment["end"]
	var direction := (finish - start).normalized()
	var right := direction.cross(Vector3.UP).normalized()
	var road_up := right.cross(direction).normalized()
	var road_basis := Basis(right, road_up, -direction).orthonormalized()
	var spawn_position := start + direction * 4.0 + Vector3.UP * 0.745
	var road_spawn := Transform3D(road_basis, spawn_position)
	_place_vehicle(vehicle, road_spawn, Vector3.ZERO)
	for _step in range(Engine.physics_ticks_per_second):
		await physics_frame
	vehicle.linear_velocity = direction * 16.7
	await physics_frame
	await physics_frame
	var road_result := await _measure_named_segment(vehicle, first_segment, 3.0)
	if not _assert_stable("generated Port Aster Link", road_result):
		return
	print("PASS: generated route %s at 60 km/h; height range %.4f m, peak angular speed %.4f rad/s, minimum grounded wheels %d/4." % [
		first_segment["name"],
		road_result["height_range"],
		road_result["peak_angular_speed"],
		road_result["minimum_grounded_wheels"],
	])
	quit(0)

func _place_vehicle(vehicle: VehicleController, transform: Transform3D, velocity: Vector3) -> void:
	vehicle.freeze = true
	vehicle.global_transform = transform
	PhysicsServer3D.body_set_state(vehicle.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, transform)
	vehicle.linear_velocity = velocity
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.freeze = false

func _measure_track_run(vehicle: VehicleController, track: Node3D, duration: float) -> Dictionary:
	var height_min := INF
	var height_max := -INF
	var peak_vertical_speed := 0.0
	var peak_angular_speed := 0.0
	var minimum_grounded_wheels := 4
	var steps := int(duration * float(Engine.physics_ticks_per_second))
	for _step in range(steps):
		await physics_frame
		var height_error: float = vehicle.global_position.y - track.sample_surface_height(vehicle.global_position) - 0.745
		height_min = minf(height_min, height_error)
		height_max = maxf(height_max, height_error)
		peak_vertical_speed = maxf(peak_vertical_speed, absf(vehicle.linear_velocity.y))
		peak_angular_speed = maxf(peak_angular_speed, vehicle.angular_velocity.length())
		minimum_grounded_wheels = mini(minimum_grounded_wheels, vehicle.grounded_wheel_count)
	return {
		"height_range": height_max - height_min,
		"peak_vertical_speed": peak_vertical_speed,
		"peak_angular_speed": peak_angular_speed,
		"minimum_grounded_wheels": minimum_grounded_wheels,
		"final_position": vehicle.global_position,
		"final_compressions": vehicle.suspension_compressions,
	}

func _measure_named_segment(vehicle: VehicleController, segment: Dictionary, duration: float) -> Dictionary:
	var start: Vector3 = segment["start"]
	var finish: Vector3 = segment["end"]
	var horizontal_start := Vector2(start.x, start.z)
	var horizontal_line := Vector2(finish.x - start.x, finish.z - start.z)
	var height_min := INF
	var height_max := -INF
	var peak_vertical_speed := 0.0
	var peak_angular_speed := 0.0
	var minimum_grounded_wheels := 4
	var steps := int(duration * float(Engine.physics_ticks_per_second))
	for _step in range(steps):
		await physics_frame
		var position := vehicle.global_position
		var amount := clampf(
			(Vector2(position.x, position.z) - horizontal_start).dot(horizontal_line) / horizontal_line.length_squared(),
			0.0,
			1.0
		)
		var expected_y := lerpf(start.y, finish.y, amount)
		var height_error: float = position.y - expected_y - 0.745
		height_min = minf(height_min, height_error)
		height_max = maxf(height_max, height_error)
		peak_vertical_speed = maxf(peak_vertical_speed, absf(vehicle.linear_velocity.y))
		peak_angular_speed = maxf(peak_angular_speed, vehicle.angular_velocity.length())
		minimum_grounded_wheels = mini(minimum_grounded_wheels, vehicle.grounded_wheel_count)
	return {
		"height_range": height_max - height_min,
		"peak_vertical_speed": peak_vertical_speed,
		"peak_angular_speed": peak_angular_speed,
		"minimum_grounded_wheels": minimum_grounded_wheels,
		"final_position": vehicle.global_position,
		"final_compressions": vehicle.suspension_compressions,
	}

func _assert_stable(label: String, result: Dictionary) -> bool:
	return _expect(
		float(result["height_range"]) <= HEIGHT_RANGE_LIMIT
		and float(result["peak_angular_speed"]) <= ANGULAR_SPEED_LIMIT
		and int(result["minimum_grounded_wheels"]) == 4,
		"%s failed: height range %.4f m, peak angular speed %.4f rad/s, grounded wheels %d/4, final position %s, compression %s." % [
			label,
			float(result["height_range"]),
			float(result["peak_angular_speed"]),
			int(result["minimum_grounded_wheels"]),
			result["final_position"],
			result["final_compressions"],
		]
	)

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	quit(1)
	return false
