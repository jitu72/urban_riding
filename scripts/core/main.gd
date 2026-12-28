extends Node3D

const START_DRIVING_ARG := "--start-driving"
const DRIVE_TEST_ARG := "--drive-test"
const CAPTURE_ARG := "--capture"

var _world: WorldGenerator
var _vehicle: VehicleController
var _camera: VehicleCamera
var _hud: DrivingHud
var _save_manager := SaveManager.new()
var _profile: Dictionary = {}
var _playing := false
var _map_open := false
var _map_was_paused := false
var _restoring_profile := true
var _capture_requested := false
var _capture_frames := 0
var _time_accumulator := 0.0
var _map_accumulator := 0.0
var _debug_accumulator := 0.0
var _physics_debug_visible := false
var _capture_frame_times: Array[float] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_install_input_map()
	_profile = _save_manager.load_state()
	_world = WorldGenerator.new()
	_world.name = "PortAsterWorld"
	add_child(_world)
	_vehicle = VehicleController.new()
	_vehicle.name = "AsterC100"
	_vehicle.position = Vector3(0.0, 0.82, 7.0)
	_vehicle.paint_color = Color(String(_profile.get("paint", "#587f78")))
	add_child(_vehicle)
	_vehicle.freeze = true
	_vehicle.set_player_input_enabled(false)
	_restore_saved_vehicle_transform()
	_camera = VehicleCamera.new()
	_camera.name = "DrivingCamera"
	_camera.follow_target = _vehicle
	add_child(_camera)
	_hud = DrivingHud.new()
	_hud.name = "DrivingHud"
	add_child(_hud)
	_hud.action_requested.connect(_on_hud_action)
	_hud.paint_requested.connect(_vehicle.set_paint)
	_hud.settings_requested.connect(_on_settings_changed)
	_vehicle.telemetry_changed.connect(_hud.set_telemetry)
	_world.follow_target = _vehicle
	if _profile.has("settings"):
		_hud.restore_settings(_profile["settings"])
	if _profile.has("time"):
		_world.time_of_day = float(_profile["time"])
	if _profile.has("weather"):
		_world.weather = String(_profile["weather"])
	_world.set_conditions(_world.time_of_day, _world.weather)
	_restoring_profile = false
	_hud.show_main_menu()
	var arguments := OS.get_cmdline_user_args()
	if arguments.has(START_DRIVING_ARG) or arguments.has(DRIVE_TEST_ARG):
		_begin_drive()
	if arguments.has(DRIVE_TEST_ARG):
		_vehicle.begin_drive_test()
	if arguments.has(CAPTURE_ARG):
		_capture_requested = true
		_world.cycle_enabled = false
		_world.set_conditions(12.0, "CLEAR")
		_vehicle.position = Vector3(0.0, 0.82, 38.0)
		if not arguments.has(START_DRIVING_ARG) and not arguments.has(DRIVE_TEST_ARG):
			_begin_drive()

func _process(delta: float) -> void:
	if not is_instance_valid(_vehicle):
		return
	_time_accumulator += delta
	_map_accumulator += delta
	_debug_accumulator += delta
	if _time_accumulator >= 0.15:
		_time_accumulator = 0.0
		_hud.set_location(_world.district_at(_vehicle.global_position), _world.time_of_day, _world.weather)
	if _map_accumulator >= 0.12:
		_map_accumulator = 0.0
		_hud.set_map(_world.road_graph, _vehicle.global_position, -_vehicle.global_transform.basis.z)
	if _debug_accumulator >= 0.35:
		_debug_accumulator = 0.0
		_hud.set_debug_stats(_format_debug_stats())
	if _capture_requested:
		_capture_frame_times.append(delta)
		if _capture_frame_times.size() > 180:
			_capture_frame_times.remove_at(0)
		_capture_frames += 1
		if _capture_frames == 600:
			_capture_gameplay()
		elif _capture_frames > 660:
			get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _map_open:
			_close_map()
		elif get_tree().paused:
			_resume_drive()
		elif _playing:
			_open_pause()
		else:
			_hud.show_main_menu()
	elif event.is_action_pressed("toggle_fullscreen"):
		_toggle_fullscreen()
	elif event.is_action_pressed("toggle_hud") and _playing and not _map_open:
		_hud.visible = not _hud.visible
	elif event.is_action_pressed("debug_overlay") and _playing and not _map_open:
		_hud.toggle_debug()
	elif event.is_action_pressed("physics_debug") and _playing and not _map_open:
		_physics_debug_visible = not _physics_debug_visible
		_world.set_debug_visualization(_physics_debug_visible)
		_vehicle.set_debug_visualization(_physics_debug_visible)
	elif event.is_action_pressed("full_map") and _playing:
		if _map_open:
			_close_map()
		else:
			_open_map()
	elif event.is_action_pressed("weather_cycle") and _playing and not _map_open:
		_world.cycle_weather()
	elif event.is_action_pressed("time_cycle") and _playing and not _map_open:
		_world.cycle_time()

func _on_hud_action(action: String) -> void:
	match action:
		"free_drive":
			_begin_drive()
		"garage":
			_hud.show_garage()
		"settings":
			_hud.show_settings()
		"credits":
			_hud.show_credits()
		"exit":
			get_tree().quit()
		"resume":
			_resume_drive()
		"pause":
			_open_pause()
		"map":
			_open_map()
		"close_map":
			_close_map()
		"reset":
			_recover_from_pause()
		"time":
			_world.cycle_time()
		"weather":
			_world.cycle_weather()
		"save":
			var save_error := _save_game()
			_hud.set_saved("DRIVE SAVED" if save_error == OK else "SAVE FAILED")
		"back":
			if _playing:
				_hud.show_pause_menu()
			else:
				_hud.show_main_menu()
		"main_menu":
			_return_to_main_menu()

func _begin_drive() -> void:
	_map_open = false
	_playing = true
	_vehicle.freeze = false
	get_tree().paused = false
	_vehicle.set_player_input_enabled(true)
	_hud.set_playing(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _resume_drive() -> void:
	_begin_drive()

func _open_pause() -> void:
	if _playing and not _map_open:
		get_tree().paused = true
		_vehicle.set_player_input_enabled(false)
		_hud.show_pause_menu()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _open_map() -> void:
	if not _playing or _map_open:
		return
	_map_was_paused = get_tree().paused
	_map_open = true
	get_tree().paused = true
	_vehicle.set_player_input_enabled(false)
	_hud.show_map(_world.road_graph, _vehicle.global_position, -_vehicle.global_transform.basis.z)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_map() -> void:
	if not _map_open:
		return
	_map_open = false
	if _map_was_paused:
		get_tree().paused = true
		_vehicle.set_player_input_enabled(false)
		_hud.show_pause_menu()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_resume_drive()

func _recover_from_pause() -> void:
	_map_open = false
	_vehicle.reset_to_safe_position()
	_resume_drive()

func _return_to_main_menu() -> void:
	_map_open = false
	get_tree().paused = false
	_playing = false
	_vehicle.set_player_input_enabled(false)
	_vehicle.freeze = true
	var save_error := _save_game()
	if save_error != OK:
		push_warning("Could not save before returning to the main menu: %s" % error_string(save_error))
	_hud.show_main_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _restore_saved_vehicle_transform() -> void:
	var position_variant: Variant = _profile.get("position", Vector3(0.0, 0.0, 7.0))
	var rotation_variant: Variant = _profile.get("rotation", Vector3.ZERO)
	var saved_position := Vector3(0.0, 0.0, 7.0)
	var saved_yaw := 0.0
	if position_variant is Vector3 and position_variant.is_finite():
		saved_position = position_variant
	if rotation_variant is Vector3 and rotation_variant.is_finite():
		if absf(rotation_variant.x) <= 0.65 and absf(rotation_variant.z) <= 0.65:
			saved_yaw = wrapf(rotation_variant.y, -PI, PI)
	_vehicle.global_transform = _world.get_safe_vehicle_spawn_transform(saved_position, saved_yaw)

func _on_settings_changed(settings: Dictionary) -> void:
	var resolution: Vector2i = Vector2i(1920, 1080) if settings["resolution"] == "1920 x 1080" else Vector2i(1600, 900)
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_size(resolution)
	var master_volume := clampf(float(settings["volume"]), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(0, is_zero_approx(master_volume))
	_world.cycle_enabled = bool(settings["cycle"])
	_camera.camera_shake = bool(settings["shake"])
	if bool(settings["fullscreen"]):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_profile["settings"] = settings.duplicate(true)
	if not _restoring_profile:
		var save_error := _save_manager.save_state(_profile)
		if save_error != OK:
			push_warning("Could not persist urban_riding settings: %s" % error_string(save_error))

func _save_game() -> Error:
	_profile["paint"] = _vehicle.paint_color.to_html(false)
	_profile["position"] = _vehicle.global_position
	_profile["rotation"] = _vehicle.global_rotation
	_profile["time"] = _world.time_of_day
	_profile["weather"] = _world.weather
	_profile["settings"] = _hud.get_settings()
	return _save_manager.save_state(_profile)

func _toggle_fullscreen() -> void:
	var fullscreen := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN
	)

func _capture_gameplay() -> void:
	var directory := ProjectSettings.globalize_path("res://artifacts/screenshots")
	DirAccess.make_dir_recursive_absolute(directory)
	var path := directory.path_join("urban_riding_downtown_day.png")
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(path)
	if error == OK:
		print("Captured actual gameplay frame: %s (%dx%d)" % [path, image.get_width(), image.get_height()])
		var sorted_times := _capture_frame_times.duplicate()
		sorted_times.sort()
		var average := 0.0
		for frame_time in sorted_times:
			average += frame_time
		average /= maxf(1.0, float(sorted_times.size()))
		var percentile_index := clampi(int(float(sorted_times.size() - 1) * 0.95), 0, maxi(sorted_times.size() - 1, 0))
		var p95: float = float(sorted_times[percentile_index]) if not sorted_times.is_empty() else 0.0
		print(
			"Render sample: %.1f FPS average, %.2f ms p95 frame, %d draw calls, %.2f ms physics" % [
				1.0 / maxf(average, 0.0001),
				p95 * 1000.0,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			]
		)
	else:
		push_error("Could not write gameplay screenshot: %s" % error_string(error))

func _format_debug_stats() -> String:
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var visible_objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var memory_mib := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	return "URBAN RIDING  /  DEBUG\nFPS      %d\nFRAME    %.2f ms\nPHYSICS  %.2f ms\nDRAWS    %d\nVISIBLE OBJECTS %d\nMEMORY   %.0f MiB\nPOS      %.0f, %.1f, %.0f\nRENDERER %s\n%s\n%s\nF7 PHYSICS VISUALS" % [
		Engine.get_frames_per_second(),
		process_ms,
		physics_ms,
		draw_calls,
		visible_objects,
		memory_mib,
		_vehicle.global_position.x,
		_vehicle.global_position.y,
		_vehicle.global_position.z,
		RenderingServer.get_video_adapter_name(),
		_vehicle.get_vehicle_debug_stats(),
		_world.get_world_debug_stats(),
	]

func _install_input_map() -> void:
	_add_key_action("accelerate", KEY_W)
	_add_key_action("brake", KEY_S)
	_add_key_action("steer_left", KEY_A)
	_add_key_action("steer_right", KEY_D)
	_add_key_action("handbrake", KEY_SPACE)
	_add_key_action("camera_next", KEY_C)
	_add_key_action("camera_look_behind", KEY_V)
	_add_key_action("headlights", KEY_L)
	_add_key_action("indicator_left", KEY_Q)
	_add_key_action("indicator_right", KEY_E)
	_add_key_action("hazards", KEY_X)
	_add_key_action("reset_vehicle", KEY_R)
	_add_key_action("pause", KEY_ESCAPE)
	_add_key_action("toggle_fullscreen", KEY_F)
	_add_key_action("toggle_hud", KEY_F6)
	_add_key_action("debug_overlay", KEY_F3)
	_add_key_action("full_map", KEY_M)
	_add_key_action("weather_cycle", KEY_F4)
	_add_key_action("time_cycle", KEY_F5)
	_add_key_action("physics_debug", KEY_F7)
	var accelerate_axis := InputEventJoypadMotion.new()
	accelerate_axis.axis = JOY_AXIS_TRIGGER_RIGHT
	accelerate_axis.axis_value = 1.0
	_add_event("accelerate", accelerate_axis)
	var brake_axis := InputEventJoypadMotion.new()
	brake_axis.axis = JOY_AXIS_TRIGGER_LEFT
	brake_axis.axis_value = 1.0
	_add_event("brake", brake_axis)
	var left_axis := InputEventJoypadMotion.new()
	left_axis.axis = JOY_AXIS_LEFT_X
	left_axis.axis_value = -1.0
	_add_event("steer_left", left_axis)
	var right_axis := InputEventJoypadMotion.new()
	right_axis.axis = JOY_AXIS_LEFT_X
	right_axis.axis_value = 1.0
	_add_event("steer_right", right_axis)

func _add_key_action(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.18)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	_add_event(action, event)

func _add_event(action: String, event: InputEvent) -> void:
	for existing in InputMap.action_get_events(action):
		if existing.as_text() == event.as_text():
			return
	InputMap.action_add_event(action, event)

