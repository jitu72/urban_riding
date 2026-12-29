extends SceneTree

const DIR := "res://artifacts/screenshots/multi_map/"
const NAMES := ["02_port_aster", "03_hatirjheel", "04_tideway_keys", "05_liberty_city"]
var game: Node
var hud: DrivingHud
var car: VehicleController
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failed = true

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(DIR + label + ".png") == OK, "Capture " + label)

func click(label: String, index := 0) -> void:
	await process_frame
	await process_frame
	for button in hud._page_content.find_children("*", "Button", true, false):
		if button.text == label:
			if index == 0:
				button.grab_focus()
				button.pressed.emit()
				await process_frame
				await process_frame
				return
			index -= 1
	push_error("Missing control " + label)
	quit(1)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	hud = game._hud
	game.loading_progress_changed.connect(func(stage: String, _value: float) -> void: print(stage))
	car = game._vehicle
	await frames(20)
	if OS.get_cmdline_user_args().has("--restore"):
		await click("CONTINUE DRIVING")
		await frames(60)
		check(game._active_map_id == &"liberty_city" and game._profile.spawn_location == "The Exchange", "Restore map and spawn")
		check(car.position.distance_to(game._profile.position) < 3, "Restore saved position")
		print("Restored ", game._active_map_id, " at ", car.position)
		quit(int(failed))
		return
	await shot("00_main_menu")
	await click("SETTINGS")
	await frames(12)
	await shot("19_settings")
	game._toggle_fullscreen()
	await frames(20)
	print("Fullscreen mode ",root.mode)
	game._toggle_fullscreen()
	await frames(20)
	await click("BACK")
	for cycle in (1 if OS.get_cmdline_user_args().has("--quick") else 5):
		for i in 4:
			if game._playing:
				game._open_pause()
			await click("CHANGE MAP")
			var settings := hud.get_settings()
			settings.resolution = DrivingHud.RESOLUTIONS[i]
			settings.quality = ["Low","Medium","High","Custom"][i]
			hud.restore_settings(settings)
			await frames(18)
			await click("SELECT", i)
			await frames(18)
			var choices := hud._page_content.find_children("*", "OptionButton", true, false)
			var index := 1 if i == 2 else 0
			if i == 3 and cycle == 4:
				index = 6
			choices[0].select(index)
			choices[0].item_selected.emit(index)
			choices[1].select(2)
			choices[2].select(1)
			if cycle == 0:
				await shot(["01_map_selection","selector_dhaka","18_spawn_selection","selector_liberty"][i])
				print("Selector ", root.size, " end ", hud._page_content.get_global_rect().end)
				check(root.size == [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1600,900),Vector2i(1920,1080)][i], "Window size mismatch")
				check(hud._page_content.get_global_rect().end.y <= 1080, "Menu overflow")
			await click("START DRIVING")
			if cycle == 0 and i == 3:
				await shot("16_loading_screen")
			while game._map_switch_pending:
				await process_frame
			var world := game._world as MapWorld
			check(game._active_map_id == game._map_definitions[i].id and game._playing and not paused, "Switch failed")
			check(get_nodes_in_group("active_map_world").size() == 1 and get_nodes_in_group("vehicle_camera").size() == 1, "Duplicate nodes")
			car.set_test_controls(0,0,0,false)
			await frames(60)
			if cycle != 0:
				continue
			await shot(NAMES[i])
			if OS.get_cmdline_user_args().has("--quick"):
				continue
			if OS.get_cmdline_user_args().has("--cycles"):
				if i == 1:
					game._camera.camera_mode = 3
					await frames(30)
					await shot("cockpit_1")
					game._camera.camera_mode = 0
					await frames(1800)
					check(car.grounded_wheel_count >= 3 and absf(car.linear_velocity.y)<0.1, "Deck stability")
				continue
			var y := car.position.y
			var peak := 0.0
			var velocity := 0.0
			for tick in 1800:
				await physics_frame
				peak = maxf(peak, absf(car.position.y - y))
				velocity = maxf(velocity, absf(car.linear_velocity.y))
			print(game._active_map_id, " 30s peak height delta ", peak, " max |vy| ", velocity)
			check(peak < 0.1 and velocity < 0.5, "Stationary bounce")
			if i == 2:
				await shot("17_vehicle_stability")
			for mode in 4:
				game._camera.cycle_camera()
				await frames(16)
				if mode == 2:
					await shot("08_first_person" if i == 3 else "cockpit_%d" % i)
			for start in world.get_start_locations():
				game._place_vehicle(start.transform)
				await frames(65)
				check(car.grounded_wheel_count >= 3 and car.position.distance_to(start.transform.origin) < 1, "Unsafe start " + start.name)
			game._place_vehicle(world.get_start_locations()[index].transform)
			await frames(30)
			var before := car.position
			car.set_test_controls(1,0,0,false)
			await frames(150)
			check(car.position.distance_to(before) > 5, "Forward driving")
			if i == 2:
				await shot("07_tideway_keys_bridge")
			if i == 3:
				await shot("06_liberty_city_downtown")
			car.set_test_controls(0,1,0,false)
			await frames(155)
			check(car.linear_velocity.dot(-car.basis.z) < -0.5, "Reverse")
			if i == 2:
				await shot("09_reverse_driving")
			car.set_test_controls(0,0,0,true)
			if i == 3:
				game._open_map()
				await frames(4)
				await shot("12_full_map")
				await click("CLOSE MAP")
				world.set_conditions(23,"CLEAR")
				await frames(40)
				await shot("13_night_driving")
				world.set_conditions(12,"RAIN")
				await frames(90)
				await shot("14_rain_driving")
				game._open_pause()
				await click("CHANGE MAP")
				await shot("15_map_switching")
				game._close_map_selector()
				game._resume_drive()
		print("Cycle ", cycle+1, " static bytes ", OS.get_static_memory_usage(), " nodes ", get_node_count())
	check(game._save_game() == OK, "Save failed")
	quit(int(failed))
