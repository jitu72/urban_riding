extends SceneTree

const TEST_SEEDS := [4078, 41, 8137, 99173]
const TREE_CLEARANCE_EXTRA := 0.75 + 1.7 + 0.26 + 1.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var baseline_positions: Array[Vector3] = []
	for seed_value in TEST_SEEDS:
		var world := WorldGenerator.new()
		world.generation_seed = seed_value
		root.add_child(world)
		await process_frame
		await physics_frame

		if not _expect(world.vegetation_positions.size() > 0, "Each seed must retain roadside vegetation."):
			return
		if not _expect(world.get_tree_placement_violations().is_empty(), "No generated tree may violate a road or prop exclusion."):
			return
		if not _expect(
			world.active_tree_collision_count == world.vegetation_positions.size(),
			"Every rendered tree trunk must have one active collision shape."
		):
			return
		for tree_position in world.vegetation_positions:
			for road_segment in world.road_segments:
				var start: Vector3 = road_segment["start"]
				var finish: Vector3 = road_segment["end"]
				var line := finish - start
				var nearest_t := clampf((tree_position - start).dot(line) / maxf(line.length_squared(), 0.0001), 0.0, 1.0)
				var nearest := start + line * nearest_t
				var required_clearance := float(road_segment["width"]) * 0.5 + TREE_CLEARANCE_EXTRA
				if not _expect(
					tree_position.distance_to(nearest) >= required_clearance - 0.01,
					"Tree placement must clear every actual road segment footprint."
				):
					return

		if seed_value == TEST_SEEDS[0]:
			baseline_positions = world.vegetation_positions.duplicate()
		var chunks := world.get_tree_collision_chunk_keys()
		if not _expect(not chunks.is_empty(), "Generated trees must be grouped into collision chunks."):
			return
		var first_chunk: Vector2i = chunks[0]
		var active_before := world.active_tree_collision_count
		world.set_tree_collision_chunk_active(first_chunk, false)
		await physics_frame
		if not _expect(world.active_tree_collision_count < active_before, "Tree chunk unload must deactivate its trunk shapes."):
			return
		world.set_tree_collision_chunk_active(first_chunk, true)
		await physics_frame
		if not _expect(
			world.active_tree_collision_count == active_before,
			"Tree chunk reload must restore all trunk shapes."
		):
			return
		print("PASS: seed %d generated %d clear trees with matching trunk collisions." % [
			seed_value,
			world.vegetation_positions.size(),
		])
		world.queue_free()
		await process_frame

	var repeated_world := WorldGenerator.new()
	repeated_world.generation_seed = TEST_SEEDS[0]
	root.add_child(repeated_world)
	await process_frame
	if not _expect(
		repeated_world.vegetation_positions == baseline_positions,
		"Regenerating the same seed must produce the same safe tree layout."
	):
		return
	print("PASS: four seeds, zero invalid tree positions, deterministic placement, chunk collision reload")
	quit(0)

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	quit(1)
	return false
