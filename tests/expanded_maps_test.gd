extends SceneTree

const SELECTION_PATH := "user://urban_riding_map_selection.cfg"
const TEST_IDS: Array[StringName] = [&"port_aster", &"hatirjheel_dhaka", &"tideway_keys", &"liberty_city"]

var _had_selection := false
var _selection_bytes := PackedByteArray()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_preserve_selection()
	var scene := load("res://scenes/main.tscn") as PackedScene
	if not _expect(scene != null, "The main scene must load."):
		_finish(false)
		return
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	var ids: Array[StringName] = []
	for definition: MapDefinition in game._map_definitions:
		ids.append(definition.id)
	for map_id in TEST_IDS:
		if map_id == &"liberty_city" and not ids.has(map_id):
			print("SKIP: Liberty City local data is unavailable.")
			continue
		if not _expect(ids.has(map_id), "Expected map %s must be registered." % map_id):
			_finish(false)
			return
	if not _expect(ids.size() == 4, "All four maps must be available in this workspace."):
		_finish(false)
		return
	var map_order: Array[StringName] = TEST_IDS.duplicate()
	for cycle in range(5):
		for map_id in map_order:
			if StringName(game._active_map_id) != map_id:
				if not await _switch_map(game, map_id):
					_finish(false)
					return
			var world := game._world as MapWorld
			if not await _verify_world(game, world, map_id):
				_finish(false)
				return
			if not _expect(
				game.get_tree().get_nodes_in_group("active_map_world").size() == 1,
				"Only one map world may remain active after switching.",
			):
				_finish(false)
				return
		print("PASS: completed map-switch cycle %d across all registered worlds." % (cycle + 1))
	print("PASS: all maps, starts, water masks, minimap UVs, movement, and repeated cleanup.")
	_finish(true)

func _verify_world(game: Node, world: MapWorld, map_id: StringName) -> bool:
	var definition := game._map_definition as MapDefinition
	var bounds := world.get_map_bounds()
	if not _expect(bounds == definition.map_bounds, "%s bounds must match its registry definition." % map_id):
		return false
	var starts := world.get_start_locations()
	var expected_starts := 7 if map_id in [&"tideway_keys", &"liberty_city", &"hatirjheel_dhaka"] else 1
	if not _expect(starts.size() == expected_starts, "%s must expose all %d starting locations." % [map_id, expected_starts]):
		return false
	if map_id == &"tideway_keys":
		var tideway := world as TidewayKeysWorld
		if not _expect(
			tideway.road_graph.size() == 68 and tideway._data["buildings"].size() == 586,
			"Tideway Keys must use its supplied roads and buildings.",
		):
			return false
	elif map_id == &"liberty_city":
		var liberty := world as LibertyCityWorld
		if not _expect(
			liberty.road_graph.size() == 22004
			and liberty._data["buildings"].size() == 2086
			and liberty._data["places"].size() == 263,
			"Liberty City must preserve the supplied 22,004 road rows, 2,086 buildings, and districts.",
		):
			return false
	if world.get_map_atlas() != null:
		var texture_aspect := float(world.get_map_atlas().get_width()) / float(world.get_map_atlas().get_height())
		var bounds_aspect := bounds.size.x / bounds.size.y
		if not _expect(is_equal_approx(texture_aspect, bounds_aspect), "%s atlas must retain its world aspect ratio." % map_id):
			return false
	var minimap := CityMinimap.new()
	minimap.size = Vector2(400, 300)
	minimap.full = true
	minimap.update_map(world.road_graph, Vector3.ZERO, Vector3.FORWARD, bounds, world.get_map_atlas())
	var minimum_uv := minimap._world_to_map_uv(Vector3(bounds.position.x, 0.0, bounds.position.y))
	var maximum_uv := minimap._world_to_map_uv(Vector3(bounds.end.x, 0.0, bounds.end.y))
	if not _expect(
		minimum_uv.is_equal_approx(Vector2.ZERO) and maximum_uv.is_equal_approx(Vector2.ONE),
		"%s minimap coordinate conversion must use its exact map bounds." % map_id,
	):
		return false
	minimap.free()
	var outside := Vector3(bounds.position.x - 100.0, 0.0, bounds.position.y - 100.0)
	if not _expect(world.in_water(outside), "%s must reject positions outside its bounds." % map_id):
		return false
	var fallback := world.get_safe_vehicle_spawn_transform(outside, 0.0)
	if not _expect(
		fallback.origin.distance_to(world.get_default_spawn_transform().origin) < 0.01,
		"%s must replace an invalid saved position with its default spawn." % map_id,
	):
		return false
	for start in starts:
		var transform: Transform3D = start["transform"]
		if not _expect(
			bounds.has_point(Vector2(transform.origin.x, transform.origin.z))
			and not world.in_water(transform.origin),
			"%s spawn %s must be within land bounds." % [map_id, start["name"]],
		):
			return false
	if map_id in [&"tideway_keys", &"liberty_city"]:
		if not await _verify_new_map_driving(game, world, starts, map_id):
			return false
	print("PASS: %s map definition, %d starts, bounds, atlas/minimap, and safe-save fallback." % [map_id, starts.size()])
	return true

func _verify_new_map_driving(
	game: Node,
	world: MapWorld,
	starts: Array[Dictionary],
	map_id: StringName,
) -> bool:
	var vehicle := game.get_node("AsterC100") as VehicleController
	vehicle.freeze = false
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	for start in starts:
		var transform: Transform3D = start["transform"]
		if world.in_water(transform.origin):
			return _expect(false, "%s spawn %s is underwater." % [map_id, start["name"]])
		vehicle.global_transform = transform
		vehicle.linear_velocity = Vector3.ZERO
		vehicle.angular_velocity = Vector3.ZERO
		for _frame in range(55):
			await physics_frame
		if not _expect(
			vehicle.grounded_wheel_count >= 3,
			"%s spawn %s must settle onto the ground." % [map_id, start["name"]],
		):
			vehicle.freeze = true
			return false
	var before_forward := vehicle.global_position
	vehicle.set_test_controls(1.0, 0.0, 0.0, false)
	for _frame in range(150):
		await physics_frame
	var forward_distance := vehicle.global_position.distance_to(before_forward)
	vehicle.set_test_controls(0.0, 1.0, 0.0, false)
	for _frame in range(45):
		await physics_frame
	vehicle.set_test_controls(0.0, 1.0, 0.0, false)
	for _frame in range(90):
		await physics_frame
	var reverse_speed := vehicle.linear_velocity.dot(-vehicle.global_transform.basis.z)
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	vehicle.freeze = true
	if not _expect(forward_distance > 2.0, "%s must support forward driving." % map_id):
		return false
	if not _expect(reverse_speed < -0.5, "%s must support the shared reverse transmission." % map_id):
		return false
	print("PASS: %s all seven grounded spawns, forward drive %.1f m, reverse %.1f km/h." % [
		map_id,
		forward_distance,
		absf(reverse_speed) * 3.6,
	])
	return true

func _switch_map(game: Node, map_id: StringName) -> bool:
	game.call("_switch_map", map_id)
	for _frame in range(360):
		await process_frame
		if not bool(game._map_switch_pending):
			return _expect(
				StringName(game._active_map_id) == map_id,
				"Map switch must activate %s." % map_id,
			)
	return _expect(false, "Map switch to %s must finish within six seconds." % map_id)

func _preserve_selection() -> void:
	var path := ProjectSettings.globalize_path(SELECTION_PATH)
	_had_selection = FileAccess.file_exists(path)
	if _had_selection:
		_selection_bytes = FileAccess.get_file_as_bytes(path)

func _restore_selection() -> void:
	var path := ProjectSettings.globalize_path(SELECTION_PATH)
	if _had_selection:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			push_error("Could not restore the user's map selection after the expanded-map test.")
			return
		file.store_buffer(_selection_bytes)
	elif FileAccess.file_exists(path):
		var remove_error := DirAccess.remove_absolute(path)
		if remove_error != OK:
			push_error("Could not remove the test map selection: %s" % error_string(remove_error))

func _finish(success: bool) -> void:
	_restore_selection()
	quit(0 if success else 1)

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	return false
