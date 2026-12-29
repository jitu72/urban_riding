extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var car := game.get_node("AsterC100") as VehicleController
	if OS.get_cmdline_user_args().has("--compact"):
		root.size = Vector2i(640, 360)
	for id in [&"tideway_keys", &"liberty_city"]:
		if OS.get_cmdline_user_args().has("--current-only") and id != game._active_map_id:
			continue
		if game._active_map_id != id:
			game._switch_map(id)
			while game._map_switch_pending:
				await process_frame
		if game._active_map_id != id:
			quit(1)
			return
		game._begin_drive()
		var world := game._world as MapWorld
		var starts := world.get_start_locations()
		var start_ms := Time.get_ticks_msec()
		var frames := Engine.get_frames_drawn()
		var distance := 0.0
		var moving := 0
		var leg := 0
		var ticks := 0
		var still := 0
		var cells := {}
		while moving < 18000:
			if ticks % 780 == 0 or still > 90:
				car.reset_to_transform(starts[leg % starts.size()].transform)
				leg += 1
				still = 0
			var speed := car.linear_velocity.length()
			var steer := 0.0 if ticks % 780 < 350 else sin(ticks * 0.025) * 0.13
			car.set_test_controls(0.85 if speed < 22 else 0.0, 0, steer, false)
			await physics_frame
			ticks += 1
			if speed > 1:
				moving += 1
				still = 0
				distance += speed / 60
			else:
				still += 1
			var cell: Vector2i = world._cell(car.global_position)
			cells[cell] = true
			if ticks % 3600 == 0:
				print(id, " moving seconds ", moving / 60.0, " cells ", cells.size())
			if not car.global_position.is_finite() or absf(car.global_position.y) > 6 or ticks > 45000:
				push_error("Unstable vehicle or insufficient driving")
				quit(1)
				return
		var elapsed := (Time.get_ticks_msec() - start_ms) / 1000.0
		print(id, " ", root.size, " elapsed ", elapsed, " FPS ", (Engine.get_frames_drawn() - frames) / elapsed, " m ", distance, " cells ", cells.size())
		if cells.size() < 7:
			quit(1)
			return
	quit(0)
