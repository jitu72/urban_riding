extends SceneTree

var failed := false
var signals_seen: Array[StringName] = []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func _run() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	var previous := game.get_current_map() as MapDefinition
	var invalid := previous.duplicate() as MapDefinition
	invalid.id = &"missing"
	invalid.map_data_path = "res://nonexistent_map.json"
	check(not game.register_map(invalid), "An incomplete installation must not register")
	check(not game.register_map(previous), "Reject duplicate IDs")
	game.map_loading_failed.connect(func(id: StringName, _message: String) -> void: signals_seen.append(id))
	await game._switch_map(invalid.id)
	check(game.get_current_map() == previous and signals_seen == [&"missing"], "Failure should retain world and report ID")
	game._close_map_selector()
	for definition in game.get_available_maps():
		check(definition.map_atlas != null and definition.spawn_names.size() == definition.spawn_positions.size(), "Incomplete selection data")
		var old_world := weakref(game._world) as WeakRef
		await game._switch_map(definition.id, {}, true)
		check(old_world.get_ref() == null, "Old world still retained")
		var world := game._world as MapWorld
		check(world.map_definition == definition, "Wrong definition")
		check(game._hud._minimap.map_atlas == definition.map_atlas, "Stale minimap")
		check(game._vehicle.linear_velocity.is_zero_approx() and game._vehicle.angular_velocity.is_zero_approx(), "Stale velocity")
		if not (world is LibertyCityWorld or world is TidewayKeysWorld):
			continue
		var metres := 0.0
		var samples := 0
		for line in world.road_graph:
			for i in range(1, line.size()):
				var a := line[i-1]
				var b := line[i]
				var steps := maxi(1, ceili(a.distance_to(b) / 2.0))
				metres += a.distance_to(b)
				for j in range(steps+1):
					check(not world.in_water(a.lerp(b, float(j)/steps)), "Water on route")
					samples += 1
		if world is LibertyCityWorld:
			check(absf(metres - 193922.53) < 2, "Liberty road length changed")
		var starts := world.get_start_locations()
		for i in starts.size():
			var t: Transform3D = starts[i].transform
			check(t.origin.is_equal_approx(definition.spawn_positions[i]), "Spawn marker misalignment")
			check(world.get_safe_vehicle_spawn_transform(t.origin,t.basis.get_euler().y).origin.distance_to(t.origin) < 0.5, "Unsafe restore at " + starts[i].name)
		print(definition.id, " route metres ", metres, " samples ", samples)
	quit(int(failed))
