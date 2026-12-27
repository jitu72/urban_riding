extends SceneTree

const ROAD_CLEARANCE := 0.745
const TEST_SECONDS := 3.0
const START := Vector3(-90.0, 1.3333 + ROAD_CLEARANCE, 210.0)
const RAMP_START := Vector3(-110.0, 0.0, 190.0)
const RAMP_SEAM := Vector3(-80.0, 2.0, 220.0)
const RAMP_END := Vector3(-42.0, 6.0, 250.0)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var vehicle := scene.get_node("AsterC100") as VehicleController
	var user_args := OS.get_cmdline_user_args()
	scene.call("_begin_drive")
	vehicle.contact_monitor = true
	vehicle.max_contacts_reported = 16
	vehicle.set_physics_diagnostics_enabled(true)
	vehicle.freeze = true
	var tangent := (RAMP_SEAM - RAMP_START).normalized()
	var right := tangent.cross(Vector3.UP).normalized()
	var road_up := right.cross(tangent).normalized()
	var road_basis := Basis(right, road_up, -tangent).orthonormalized()
	PhysicsServer3D.body_set_state(
		vehicle.get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM,
		Transform3D(road_basis, START)
	)
	vehicle.linear_velocity = tangent * 16.7
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.freeze = false
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	await physics_frame

	var output_path := "user://road_ramp_stability_after.csv"
	if not user_args.is_empty():
		output_path = "user://" + user_args[0]
	var log := FileAccess.open(output_path, FileAccess.WRITE)
	if log == null:
		push_error("Could not create ramp diagnostic: %s" % error_string(FileAccess.get_open_error()))
		quit(1)
		return
	log.store_csv_line(PackedStringArray([
		"elapsed_s", "x", "y", "z", "expected_road_y", "height_error",
		"vx", "vy", "vz", "pitch_deg", "roll_deg", "angular_x", "angular_y", "angular_z", "grounded_wheels",
		"active_contacts", "active_contact_names", "compression_fl", "compression_fr", "compression_rl", "compression_rr",
		"force_fl_n", "force_fr_n", "force_rl_n", "force_rr_n",
		"spring_fl_n", "spring_fr_n", "spring_rl_n", "spring_rr_n",
		"damping_fl_n", "damping_fr_n", "damping_rl_n", "damping_rr_n",
		"surface_fl", "surface_fr", "surface_rl", "surface_rr",
		"extended_hit_fl", "extended_hit_fr", "extended_hit_rl", "extended_hit_rr",
		"normal_fl_x", "normal_fl_y", "normal_fl_z",
		"normal_fr_x", "normal_fr_y", "normal_fr_z",
		"normal_rl_x", "normal_rl_y", "normal_rl_z",
		"normal_rr_x", "normal_rr_y", "normal_rr_z",
	]))
	var error_min := INF
	var error_max := -INF
	var peak_vertical_speed := 0.0
	var peak_angular_speed := 0.0
	var minimum_grounded_wheels := 4
	var steps := int(TEST_SECONDS * float(Engine.physics_ticks_per_second))
	for step in range(steps):
		await physics_frame
		var position := vehicle.global_position
		var expected_y := _road_height_at(position)
		var height_error := position.y - expected_y - ROAD_CLEARANCE
		error_min = minf(error_min, height_error)
		error_max = maxf(error_max, height_error)
		peak_vertical_speed = maxf(peak_vertical_speed, absf(vehicle.linear_velocity.y))
		peak_angular_speed = maxf(peak_angular_speed, vehicle.angular_velocity.length())
		minimum_grounded_wheels = mini(minimum_grounded_wheels, vehicle.grounded_wheel_count)
		var row := PackedStringArray([
			"%.4f" % (float(step + 1) / float(Engine.physics_ticks_per_second)),
			"%.5f" % position.x, "%.5f" % position.y, "%.5f" % position.z,
			"%.5f" % expected_y, "%.5f" % height_error,
			"%.5f" % vehicle.linear_velocity.x, "%.5f" % vehicle.linear_velocity.y, "%.5f" % vehicle.linear_velocity.z,
			"%.4f" % rad_to_deg(vehicle.global_rotation.x), "%.4f" % rad_to_deg(vehicle.global_rotation.z),
			"%.5f" % vehicle.angular_velocity.x, "%.5f" % vehicle.angular_velocity.y, "%.5f" % vehicle.angular_velocity.z,
			str(vehicle.grounded_wheel_count), str(vehicle.get_colliding_bodies().size()),
			";".join(_colliding_body_names(vehicle)),
		])
		for compression in vehicle.suspension_compressions:
			row.append("%.5f" % compression)
		for force in vehicle.suspension_forces:
			row.append("%.3f" % force)
		for force in vehicle.suspension_spring_forces:
			row.append("%.3f" % force)
		for force in vehicle.suspension_damping_forces:
			row.append("%.3f" % force)
		for surface_name in vehicle.suspension_surface_names:
			row.append(surface_name)
		row.append_array(_extended_ray_results(vehicle))
		for normal in vehicle.suspension_normals:
			row.append_array(PackedStringArray([
				"%.4f" % normal.x, "%.4f" % normal.y, "%.4f" % normal.z,
			]))
		log.store_csv_line(row)
	log.flush()
	log.close()
	print("Ramp seam trace: height-error range %.4f m, peak |vy| %.4f m/s, peak angular speed %.4f rad/s." % [
		error_max - error_min,
		peak_vertical_speed,
		peak_angular_speed,
	])
	print("Minimum grounded wheels: %d/4." % minimum_grounded_wheels)
	if error_max - error_min > 0.08 or peak_angular_speed > 0.5 or minimum_grounded_wheels < 4:
		push_error("Ramp suspension stability regression: height range, angular speed, or wheel contact threshold exceeded.")
		quit(1)
		return
	print("Saved ramp trace: %s" % ProjectSettings.globalize_path(output_path))
	quit(0)

func _extended_ray_results(vehicle: VehicleController) -> PackedStringArray:
	var results := PackedStringArray()
	var space := vehicle.get_world_3d().direct_space_state
	for anchor_offset in vehicle._wheel_positions:
		var anchor: Vector3 = vehicle.global_transform * anchor_offset
		var query := PhysicsRayQueryParameters3D.create(anchor, anchor + Vector3.DOWN * 2.0, 1)
		query.exclude = [vehicle.get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			results.append("miss")
		else:
			var point: Vector3 = hit["position"]
			var collider := hit["collider"] as Node3D
			results.append("%.4f:%s@%.2f,%.2f,%.2f:%.2f" % [
				anchor.distance_to(point),
				str(collider.name),
				collider.global_position.x,
				collider.global_position.y,
				collider.global_position.z,
				point.y,
			])
	return results

func _colliding_body_names(vehicle: VehicleController) -> PackedStringArray:
	var names := PackedStringArray()
	for body in vehicle.get_colliding_bodies():
		names.append(body.name)
	return names

func _road_height_at(position: Vector3) -> float:
	var points := [RAMP_START, RAMP_SEAM, RAMP_END]
	var closest_distance := INF
	var nearest_height := 0.0
	for index in range(points.size() - 1):
		var start: Vector3 = points[index]
		var finish: Vector3 = points[index + 1]
		var line := finish - start
		var horizontal_position := Vector2(position.x, position.z)
		var horizontal_start := Vector2(start.x, start.z)
		var horizontal_finish := Vector2(finish.x, finish.z)
		var horizontal_line := horizontal_finish - horizontal_start
		var amount := clampf((horizontal_position - horizontal_start).dot(horizontal_line) / horizontal_line.length_squared(), 0.0, 1.0)
		var projected := horizontal_start.lerp(horizontal_finish, amount)
		var distance := horizontal_position.distance_to(projected)
		if distance < closest_distance:
			closest_distance = distance
			nearest_height = lerpf(start.y, finish.y, amount)
	return nearest_height
