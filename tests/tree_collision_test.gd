extends SceneTree

const IMPACT_SPEEDS_KMH := [10.0, 30.0, 60.0, 100.0]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := WorldGenerator.new()
	root.add_child(world)
	await process_frame
	await physics_frame
	var tree_index := _find_clear_approach(world)
	if not _expect(tree_index >= 0, "A safely placed tree must have a clear test approach."):
		return
	var tree_position: Vector3 = world.vegetation_positions[tree_index]
	var tree_scale: float = world.vegetation_scales[tree_index]
	var approach := tree_position + Vector3(0.0, 0.82, 12.0)

	for speed_kmh in IMPACT_SPEEDS_KMH:
		var vehicle := VehicleController.new()
		vehicle.position = approach
		root.add_child(vehicle)
		vehicle.set_test_controls(0.0, 0.0, 0.0, false)
		await create_timer(0.45).timeout
		vehicle.linear_velocity = Vector3(0.0, 0.0, -float(speed_kmh) / 3.6)
		var impact_seconds := maxf(0.9, 10.8 / (float(speed_kmh) / 3.6))
		await create_timer(impact_seconds).timeout
		var remaining_distance := vehicle.global_position.z - tree_position.z
		if not _expect(
			remaining_distance > -2.2,
			"Vehicle must not tunnel through a tree at %d km/h." % int(speed_kmh)
		):
			return
		if not _expect(
			vehicle.global_position.y < 3.0,
			"Tree impact must not launch the vehicle at %d km/h." % int(speed_kmh)
		):
			return
		print("PASS: %d km/h tree impact stopped/deflected at %.2f m from trunk." % [
			int(speed_kmh),
			remaining_distance,
		])
		vehicle.queue_free()
		await process_frame

	var chunks := world.get_tree_collision_chunk_keys()
	var chunk_key: Vector2i = Vector2i(
		floori(tree_position.x / 128.0),
		floori(tree_position.z / 128.0)
	)
	if not _expect(chunks.has(chunk_key), "Tree trunk must belong to an active collision chunk."):
		return
	print("PASS: trunk collision uses the generated scaled tree at %s (scale %.2f)." % [tree_position, tree_scale])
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

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	quit(1)
	return false
