extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene_resource := load("res://scenes/main.tscn") as PackedScene
	if not _expect(scene_resource != null, "Main scene must load."):
		return
	var game := scene_resource.instantiate()
	root.add_child(game)
	await process_frame

	var world := game.get_node("PortAsterWorld") as WorldGenerator
	var vehicle := game.get_node("AsterC100") as VehicleController
	if not _expect(world.road_graph.size() >= 30, "The connected city road network must be generated."):
		return
	if not _expect(world.landmarks.size() == 6, "All six district landmarks must exist."):
		return
	var road_graph_node := world.get_node("ConnectedAsphaltNetwork") as Node3D
	if not _expect(int(road_graph_node.get_meta("segment_count", 0)) >= 30, "The road graph must span the city."):
		return

	game.call("_begin_drive")
	var physics_debug_event := InputEventAction.new()
	physics_debug_event.action = "physics_debug"
	physics_debug_event.pressed = true
	game.call("_unhandled_input", physics_debug_event)
	if not _expect(
		(world.get_node("RoadAndTreeDebugGeometry") as MeshInstance3D).visible
		and (vehicle.get_node("VehiclePhysicsDebugGeometry") as MeshInstance3D).visible,
		"F7 physics visualization must expose road, tree and suspension geometry."
	):
		return
	game.call("_unhandled_input", physics_debug_event)

	vehicle.set_test_controls(1.0, 0.0, 0.0, false)
	await create_timer(2.0).timeout
	var accelerated_speed := vehicle.linear_velocity.length()
	if not _expect(vehicle.global_position.is_finite(), "Vehicle transform must remain finite while accelerating."):
		return
	if not _expect(accelerated_speed > 3.0, "The vehicle must accelerate on the road."):
		return

	vehicle.set_test_controls(0.0, 1.0, 0.0, false)
	await create_timer(0.25).timeout
	var braking_speed := vehicle.linear_velocity.length()
	if not _expect(braking_speed < accelerated_speed, "Service braking must reduce speed."):
		return
	await create_timer(1.15).timeout
	var reverse_speed := vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z)
	var reverse_wait_steps := 0
	while reverse_speed > -0.5 and reverse_wait_steps < 60:
		await physics_frame
		reverse_wait_steps += 1
		reverse_speed = vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z)
	if not _expect(reverse_speed < -0.5, "Brake input from rest must select reverse."):
		return

	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	var expected_reset_transform := world.get_safe_vehicle_spawn_transform(
		vehicle.global_position,
		vehicle.global_rotation.y
	)
	vehicle.reset_to_safe_position()
	await physics_frame
	if not _expect(
		vehicle.global_position.distance_to(expected_reset_transform.origin) < 0.2,
		"Vehicle recovery must return to the nearest map-safe spawn."
	):
		return
	if not _expect(vehicle.linear_velocity.length() < 0.1, "Vehicle recovery must clear velocity."):
		return

	print("PASS: main scene, six landmarks, road network, acceleration, braking, reverse, recovery")
	print("INFO: %d road segments; vehicle acceleration reached %.1f m/s" % [world.road_graph.size(), accelerated_speed])
	print("INFO: Color parser test: %s" % Color("30383b").to_html())
	quit(0)

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	quit(1)
	return false

