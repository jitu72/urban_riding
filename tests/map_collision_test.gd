extends SceneTree

var game: Node
var car: VehicleController
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)
	else:
		print("PASS ", label)

func impact(point: Vector3, outward: Vector3, label: String) -> bool:
	var approach := point + outward * 9
	var world := game._world as MapWorld
	if world.in_water(approach):
		return false
	var ray := PhysicsRayQueryParameters3D.create(approach + Vector3.UP, point + Vector3.UP - outward * 0.4)
	ray.exclude = [car.get_rid()]
	var hit := car.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.position.distance_to(point + Vector3.UP) > 0.6:
		return false
	car.set_test_controls(0,0,0,false)
	game._place_vehicle(Transform3D(Basis.looking_at(-outward), approach + Vector3.UP * 0.82))
	await frames(48)
	if car.position.distance_to(approach) > 1.2 or car.grounded_wheel_count < 3:
		return false
	car.linear_velocity = -outward * 10
	await frames(60)
	var gap := (car.position - point).dot(outward)
	check(gap > 0.5 and gap < 3.0 and car.position.y < 2, "%s %s gap %.2f" % [game._active_map_id, label, gap])
	if game._active_map_id == &"tideway_keys" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var path := "res://artifacts/screenshots/multi_map/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
		check(root.get_texture().get_image().save_png(path + label + ".png") == OK, "Capture " + label)
	return true

func probe(world: MapWorld, tree: bool) -> bool:
	for node in world.find_children("*", "CollisionShape3D", true, false):
		var shape: Shape3D = node.shape
		if tree and shape is CylinderShape3D and shape.radius >= 0.19 and shape.height > 2:
			var pos: Vector3 = node.global_position
			pos.y = 0
			if await impact(pos, Vector3.BACK, "10_tree_collision"):
				return true
		if tree:
			continue
		if shape is BoxShape3D and node.get_parent().has_meta("floors"):
			var p: Vector3 = node.global_position + node.global_basis.z * shape.size.z * 0.5
			p.y = 0
			if await impact(p, node.global_basis.z, "11_building_collision"):
				return true
		if shape is ConcavePolygonShape3D:
			var faces := (shape as ConcavePolygonShape3D).get_faces()
			for i in range(0, faces.size(), 6):
				var edge := faces[i+1] - faces[i]
				if edge.length() < 6:
					continue
				var mid := faces[i] + edge * 0.5
				if await impact(mid, edge.cross(Vector3.UP).normalized(), "11_building_collision"):
					return true
	return false

func _run() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	car = game._vehicle
	for definition in game.get_available_maps():
		await game._switch_map(definition.id, {"index":0,"hour":12,"weather":"CLEAR"})
		await frames(45)
		var world := game._world as MapWorld
		check(await probe(world,true), "Tree approach " + definition.display_name)
		check(await probe(world,false), "Wall approach " + definition.display_name)
		if world is TidewayKeysWorld:
			check(await impact(Vector3(-545,0,-393.05), Vector3.FORWARD, "rail"), "Channel barrier")
			for index in [1,4]:
				game._place_vehicle(world.get_start_locations()[index].transform)
				await frames(30)
				var x := car.position.x
				car.set_test_controls(1,0,0,false)
				await frames(330)
				check(car.position.x > x + 65 and car.grounded_wheel_count >= 3, "Bridge %d" % index)
			car.set_test_controls(0,0,0,false)
			game._begin_runway_sprint()
			await frames(75)
			car.set_test_controls(1,0,0,false)
			for tick in 3600:
				await physics_frame
				if game._profile.has("tideway_runway_best"):
					break
			print("Sprint ", car.position, " ", game._profile.get("tideway_runway_best"))
			check(game._profile.has("tideway_runway_best"), "Runway kilometre")
		if world is TidewayKeysWorld or world is LibertyCityWorld:
			car.set_test_controls(0,0,0,false)
			var wet := Vector3.ZERO
			for x in range(int(definition.map_bounds.position.x)+10,int(definition.map_bounds.end.x),40):
				wet = Vector3(x,0.82,definition.map_bounds.get_center().y)
				if world.in_water(wet):
					break
			check(world.in_water(wet), "Open water")
			game._place_vehicle(Transform3D(Basis.IDENTITY,wet))
			await frames(110)
			check(not world.in_water(car.position) and car.grounded_wheel_count >= 3, "Water recovery")
	quit(int(failed))
