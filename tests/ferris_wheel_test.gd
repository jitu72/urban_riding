extends SceneTree

## Verifies the reusable Ferris wheel on every map in rendered gameplay:
## placement, rotation period, upright cabins, collisions, night LEDs, LOD,
## shared instancing, configurable exports, and frame cost.

const CAPTURES := "res://artifacts/screenshots/ferris_wheel/"
const MAP_IDS: Array[StringName] = [
	&"port_aster", &"hatirjheel_dhaka", &"liberty_city", &"tideway_keys",
]

const USER_FILES := [
	"user://urban_riding_profile.cfg",
	"user://urban_riding_profile.cfg.bak",
	"user://urban_riding_map_selection.cfg",
	"user://urban_riding_settings.cfg",
]

var failed := false
var _reported := {}
var _saved_user_files := {}


func _initialize() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if not value and not _reported.has(label):
		_reported[label] = true
		push_error(label)
		failed = true


func _find_viewpoint(world: MapWorld, wheel: Node3D) -> Dictionary:
	# Choose a drivable road point with a clear, front-facing view of the wheel.
	var space := world.get_world_3d().direct_space_state
	var facing := (wheel.basis * Vector3.BACK).normalized()
	var best_score := -1e9
	var best: Dictionary = {}
	for line in world.road_graph:
		for i in range(line.size() - 1):
			var a := line[i]
			var b := line[i + 1]
			if a.distance_to(b) < 1.0:
				continue
			for t in [0.2, 0.5, 0.8]:
				var p: Vector3 = a.lerp(b, t)
				var delta := wheel.position - p
				delta.y = 0.0
				var dist := delta.length()
				if dist < 60.0 or dist > 135.0:
					continue
				var align := absf(delta.normalized().dot(facing))
				var score := align * 2.0 - absf(dist - 72.0) / 100.0
				var eye := p + Vector3.UP * 2.2
				var targets := [
					wheel.position + Vector3.UP * 2.0,
					wheel.position + Vector3.UP * 20.0,
					wheel.position + Vector3.UP * 20.0 + wheel.basis.x * 14.0,
					wheel.position + Vector3.UP * 20.0 - wheel.basis.x * 14.0,
					wheel.position + Vector3.UP * 36.0,
				]
				for target in targets:
					var query := PhysicsRayQueryParameters3D.create(eye, target)
					query.exclude = [wheel.supports.get_rid()]
					if not space.intersect_ray(query).is_empty():
						score -= 4.0
				if score > best_score:
					best_score = score
					best = {"pos": p, "dist": dist, "align": align}
	return best


func _preserve_user_state() -> void:
	for path in USER_FILES:
		if FileAccess.file_exists(path):
			_saved_user_files[path] = FileAccess.get_file_as_bytes(path)


func _restore_user_state() -> void:
	for path in USER_FILES:
		if _saved_user_files.has(path):
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file == null:
				push_error("Could not restore %s" % path)
			else:
				file.store_buffer(_saved_user_files[path])
				if file.get_error() != OK:
					push_error("Could not restore %s" % path)
		elif FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	_preserve_user_state()
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var graphical := DisplayServer.get_name() != "headless"
	if graphical:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURES))

	for id in MAP_IDS:
		await game._switch_map(id, {"index": 0, "hour": 12, "weather": "CLEAR"})
		var world := game._world as MapWorld
		var wheel := world.get_node("FerrisWheel") as Node3D
		check(wheel != null, "%s: FerrisWheel missing" % id)
		if wheel == null:
			continue
		check(wheel.cabin_count >= 16 and wheel.cabin_count <= 24, "%s: cabin count range" % id)
		check(is_equal_approx(wheel.period_seconds, 90.0), "%s: 90 second period" % id)
		check(wheel.cabins.instance_count == wheel.cabin_count, "%s: cabin instance count" % id)
		check(wheel.supports.get_child_count() >= 10, "%s: structural collision shapes" % id)

		# One full revolution using delta-based integration, with upright cabins.
		# The headless dummy renderer does not store MultiMesh transforms, so the
		# counter-rotation is checked analytically there and on actual instances
		# whenever a real rendering backend is active.
		var start_phase: float = wheel.phase
		for step in 90:
			wheel._process(1.0)
			var counter := Basis(Vector3.BACK, -wheel.phase)
			check((wheel.rotor.basis * counter).y.is_equal_approx(Vector3.UP),
				"%s: cabin counter-rotation at step %d" % [id, step])
			if graphical:
				for i in wheel.cabin_count:
					var cabin: Transform3D = wheel.cabins.get_instance_transform(i)
					check((wheel.rotor.basis * cabin.basis).y.is_equal_approx(Vector3.UP),
						"%s: cabin tilted at step %d" % [id, step])
			if step == 44:
				check(absf(angle_difference(start_phase, wheel.phase)) > 3.13, "%s: half turn" % id)
		check(absf(angle_difference(start_phase, wheel.phase)) < 0.0001, "%s: full turn in 90 s" % id)

		# Shared materials, MultiMesh batching and distance LOD.
		var meshes := 0
		for node in wheel.find_children("*", "MultiMeshInstance3D", true, false):
			meshes += 1
			check(node.multimesh != null, "%s: MultiMesh missing" % id)
			check(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				or node == wheel.lamps, "%s: shadows on structural meshes" % id)
		check(meshes >= 6, "%s: batched MultiMesh geometry" % id)
		check(wheel._lod_nodes.size() >= 2, "%s: detail LOD tiers" % id)
		for view in wheel._lod_nodes:
			check(is_equal_approx(view.visibility_range_end, wheel.detail_lod_distance),
				"%s: LOD distance" % id)

		# Placement: no roads, buildings or water in the rotating or static footprint.
		var space := world.get_world_3d().direct_space_state
		var box := BoxShape3D.new()
		box.size = Vector3(40, 34, 15)
		var footprint := PhysicsShapeQueryParameters3D.new()
		footprint.shape = box
		footprint.transform = Transform3D(wheel.basis, wheel.position + Vector3.UP * 17.6)
		footprint.exclude = [wheel.supports.get_rid()]
		for hit in space.intersect_shape(footprint):
			check(false, "%s: footprint intersects %s" % [id, hit.collider.name])
		var disc := CylinderShape3D.new()
		disc.radius = 18.5
		disc.height = 33.5
		var sweep := PhysicsShapeQueryParameters3D.new()
		sweep.shape = disc
		sweep.transform = Transform3D(wheel.basis, wheel.position + Vector3.UP * 17.85)
		sweep.exclude = [wheel.supports.get_rid()]
		for hit in space.intersect_shape(sweep):
			check(false, "%s: cabin sweep intersects %s" % [id, hit.collider.name])
		var deck_ray := PhysicsRayQueryParameters3D.create(
			wheel.position + Vector3.UP * 4.0, wheel.position
		)
		check(space.intersect_ray(deck_ray).get("collider") == wheel.supports,
			"%s: boarding deck collision" % id)
		check(not world.in_water(wheel.position), "%s: centre in water" % id)
		for corner in [Vector3(-18.5, 0, -6), Vector3(18.5, 0, -6),
				Vector3(-18.5, 0, 6), Vector3(18.5, 0, 6)]:
			check(not world.in_water(wheel.to_global(corner)), "%s: site corner in water" % id)

		# Automatic night illumination tied to the world clock.
		world.cycle_enabled = false
		for state in [[12.0, false], [17.0, false], [19.0, true], [22.0, true],
				[5.0, true], [7.0, false]]:
			world.set_conditions(float(state[0]), "CLEAR")
			wheel._process(0.0)
			check(wheel.lamps.visible == bool(state[1]), "%s: LED hour %s" % [id, state[0]])
			check(wheel.night_lights.visible == bool(state[1]), "%s: glow hour %s" % [id, state[0]])

		# Render from a nearby road with the vehicle parked facing the wheel.
		var view := _find_viewpoint(world, wheel)
		check(not view.is_empty(), "%s: road viewpoint" % id)
		if not view.is_empty():
			var road_pos: Vector3 = view.pos
			var toward := wheel.position - road_pos
			toward.y = 0.0
			var pose := world.get_safe_vehicle_spawn_transform(
				road_pos, atan2(-toward.x, -toward.z)
			)
			game._place_vehicle(pose)
			await physics_frame
			await physics_frame
			for hour in [12, 22]:
				world.set_conditions(float(hour), "CLEAR")
				for frame in 50:
					await process_frame
				if graphical:
					await RenderingServer.frame_post_draw
					var path := CAPTURES + "%s_%02d.png" % [id, hour]
					check(root.get_texture().get_image().save_png(path) == OK,
						"%s: screenshot %d" % [id, hour])
		if graphical:
			for visible_state in [false, true]:
				wheel.visible = visible_state
				for frame in 10:
					await process_frame
				var start := Time.get_ticks_usec()
				var frames := 60
				for frame in frames:
					await RenderingServer.frame_post_draw
				var average_ms := (Time.get_ticks_usec() - start) / (frames * 1000.0)
				print("%s wheel=%s ms/frame=%.2f draws=%d resolution=%s" % [
					id, visible_state, average_ms,
					int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
					root.size,
				])
		print("Checked ", id, " at ", wheel.position, " (view distance ",
			view.get("dist", -1.0), " m)")

	# Configurability of the reusable scene (size, speed, cabins, lighting).
	var custom := (load("res://scenes/landmarks/FerrisWheel.tscn") as PackedScene).instantiate() as Node3D
	custom.radius = 20.0
	custom.cabin_count = 24
	custom.period_seconds = 120.0
	custom.lights_enabled = false
	custom.standalone_hour = 22.0
	custom.detail_lod_distance = 180.0
	root.add_child(custom)
	check(is_equal_approx(custom.scale.x, 20.0 / 16.0), "custom radius scales wheel")
	check(custom.cabins.instance_count == 24, "custom cabin count")
	check(is_equal_approx(custom.period_seconds, 120.0), "custom speed")
	check(not custom.lamps.visible and not custom.night_lights.visible, "custom lights disabled")
	check(is_equal_approx(custom._lod_nodes[0].visibility_range_end, 180.0), "custom LOD distance")
	custom.free()

	_restore_user_state()
	quit(int(failed))
