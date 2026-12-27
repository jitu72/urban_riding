extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var world := scene.get_node("PortAsterWorld") as WorldGenerator
	var vehicle := scene.get_node("AsterC100") as VehicleController
	scene.call("_begin_drive")

	vehicle.set_test_controls(0.0, 1.0, 0.0, false)
	await create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	if not _expect(
		vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z) < -0.5,
		"Reverse screenshot must be captured with the vehicle actually reversing."
	):
		return
	if not _capture("urban_riding_reverse.png"):
		return

	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	vehicle.reset_to_safe_position()
	await create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	if not _capture("urban_riding_settled.png"):
		return

	var tree_index := _find_clear_approach(world)
	if not _expect(tree_index >= 0, "A safely placed tree must have a clear screenshot approach."):
		return
	var tree_position: Vector3 = world.vegetation_positions[tree_index]
	var approach := tree_position + Vector3(0.0, 0.82, 12.0)
	vehicle.freeze = true
	PhysicsServer3D.body_set_state(
		vehicle.get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM,
		Transform3D(Basis.IDENTITY, approach)
	)
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	vehicle.freeze = false
	await physics_frame
	if not _expect(vehicle.global_position.distance_to(approach) < 0.1, "Vehicle must spawn at the selected tree approach."):
		return
	vehicle.linear_velocity = Vector3(0.0, 0.0, -10.0 / 3.6)
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	await create_timer(4.5).timeout
	await RenderingServer.frame_post_draw
	var remaining_distance := vehicle.global_position.z - tree_position.z
	if not _expect(
		remaining_distance > 1.0 and remaining_distance < 5.0 and vehicle.global_position.y < 3.0,
		"Tree impact screenshot must show a stopped or deflected vehicle without a launch."
	):
		return
	if not _capture("urban_riding_tree_impact.png"):
		return
	print("PASS: captured rendered reverse, settled, and tree-impact states; trunk clearance %.2f m." % remaining_distance)
	quit(0)

func _find_clear_approach(world: WorldGenerator) -> int:
	for index in range(world.vegetation_positions.size()):
		var tree_position: Vector3 = world.vegetation_positions[index]
		var clear := true
		for distance in range(3, 13):
			var approach_point := tree_position + Vector3(0.0, 0.0, float(distance))
			if not world.is_tree_position_clear(approach_point):
				clear = false
				break
			for other_index in range(world.vegetation_positions.size()):
				if other_index == index:
					continue
				var other_tree: Vector3 = world.vegetation_positions[other_index]
				if Vector2(approach_point.x, approach_point.z).distance_to(Vector2(other_tree.x, other_tree.z)) < 0.55:
					clear = false
					break
			if not clear:
				break
		if clear:
			return index
	return -1

func _capture(filename: String) -> bool:
	var directory := ProjectSettings.globalize_path("res://artifacts/screenshots")
	DirAccess.make_dir_recursive_absolute(directory)
	var error := get_root().get_viewport().get_texture().get_image().save_png(directory.path_join(filename))
	if error != OK:
		push_error("Could not save gameplay screenshot: %s" % error_string(error))
		quit(1)
		return false
	print("Captured gameplay screenshot: %s" % filename)
	return true

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	quit(1)
	return false
