extends Node3D

const START_DRIVING_ARG := "--start-driving"
const DRIVE_TEST_ARG := "--drive-test"
const CAPTURE_ARG := "--capture"
const MAP_ARGUMENT_PREFIX := "--map="
const CAPTURE_START_PREFIX := "--capture-start="
const MAP_SELECTION_PATH := "user://urban_riding_map_selection.cfg"
const ACTIVE_WORLD_GROUP := "active_map_world"
const MAP_DEFINITIONS: Array[MapDefinition] = [
	preload("res://resources/maps/port_aster.tres"),
	preload("res://resources/maps/hatirjheel_dhaka.tres"),
]

var _world: MapWorld
var _map_definition: MapDefinition
var _active_map_id: StringName = &"port_aster"
var _vehicle: VehicleController
var _camera: VehicleCamera
var _hud: DrivingHud
var _save_manager: SaveManager
var _profile: Dictionary = {}
var _playing := false
var _map_open := false
var _map_was_paused := false
var _map_selector_open := false
var _map_selector_was_paused := false
var _map_switch_pending := false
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
	_active_map_id = _initial_map_id()
	_map_definition = _map_definition_for(_active_map_id)
	if _map_definition == null:
		push_error("Configured urban_riding map is unavailable: %s" % _active_map_id)
		get_tree().quit(1)
		return
	if _save_manager == null:
		_save_manager = _save_manager_for(_map_definition)
	_profile = _save_manager.load_state()
	_world = _new_map_world(_map_definition)
	if _world == null:
		get_tree().quit(1)
		return
	_world.name = _world_node_name(_map_definition.id)
	_world.add_to_group(ACTIVE_WORLD_GROUP)
	add_child(_world)
	_vehicle = VehicleController.new()
	_vehicle.name = "AsterC100"
	_vehicle.global_transform = _saved_vehicle_transform()
	_vehicle.paint_color = Color(String(_profile.get("paint", "#587f78")))
	add_child(_vehicle)
	_vehicle.freeze = true
	_vehicle.set_player_input_enabled(false)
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
	_hud.set_map_attribution(_active_map_id)
	_vehicle.telemetry_changed.connect(_hud.set_telemetry)
	_world.follow_target = _vehicle
	_apply_map_profile()
	_restoring_profile = false
	_hud.show_main_menu(_map_definition.display_name)
	var arguments := OS.get_cmdline_user_args()
	if arguments.has(START_DRIVING_ARG) or arguments.has(DRIVE_TEST_ARG):
		_begin_drive()
	if arguments.has(DRIVE_TEST_ARG):
		_vehicle.begin_drive_test()
	if arguments.has(CAPTURE_ARG):
		_capture_requested = true
		_world.cycle_enabled = false
		_world.set_conditions(12.0, "CLEAR")
		_vehicle.global_transform = _capture_spawn_transform(arguments)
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
		_hud.set_map(
			_world.road_graph,
			_vehicle.global_position,
			-_vehicle.global_transform.basis.z,
			_world.get_map_bounds(),
			_map_definition.map_atlas if _map_definition.map_atlas != null else _world.get_map_atlas()
		)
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
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and _playing
		and not get_tree().paused
		and not _map_selector_open
		and event.keycode >= KEY_1
		and event.keycode <= KEY_7
	):
		var start_index := int(event.keycode) - int(KEY_1)
		var starts := _world.get_start_locations()
		if start_index < starts.size():
			_vehicle.reset_to_transform(starts[start_index]["transform"])
			_hud.set_saved(String(starts[start_index]["name"]))
			return
	if event.is_action_pressed("pause"):
		if _map_selector_open:
			_close_map_selector()
		elif _map_open:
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
	elif event.is_action_pressed("map_select") and not _map_open:
		_open_map_selector()
	elif event.is_action_pressed("weather_cycle") and _playing and not _map_open:
		_world.cycle_weather()
	elif event.is_action_pressed("time_cycle") and _playing and not _map_open:
		_world.cycle_time()

func _on_hud_action(action: String) -> void:
	if action.begins_with("switch_map:"):
		_switch_map(StringName(action.trim_prefix("switch_map:")))
		return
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
		"map_select":
			_open_map_selector()
		"map_select_back":
			_close_map_selector()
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
	_map_selector_open = false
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
		_hud.show_pause_menu(_map_definition.display_name)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _open_map_selector() -> void:
	if _map_selector_open or _map_open:
		return
	_map_selector_was_paused = _playing and get_tree().paused
	_map_selector_open = true
	_hud.show_map_selector(_map_options(), _active_map_id, _map_selector_was_paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_map_selector() -> void:
	if not _map_selector_open:
		return
	_map_selector_open = false
	if _map_selector_was_paused:
		_hud.show_pause_menu(_map_definition.display_name)
		get_tree().paused = true
		_vehicle.set_player_input_enabled(false)
	else:
		_hud.show_main_menu(_map_definition.display_name)
		get_tree().paused = false
		_vehicle.set_player_input_enabled(false)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _open_map() -> void:
	if not _playing or _map_open:
		return
	_map_was_paused = get_tree().paused
	_map_open = true
	get_tree().paused = true
	_vehicle.set_player_input_enabled(false)
	_hud.show_map(
		_map_definition.display_name,
		_world.road_graph,
		_vehicle.global_position,
		-_vehicle.global_transform.basis.z,
		_world.get_map_bounds(),
		_map_definition.map_atlas if _map_definition.map_atlas != null else _world.get_map_atlas()
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_map() -> void:
	if not _map_open:
		return
	_map_open = false
	if _map_was_paused:
		get_tree().paused = true
		_vehicle.set_player_input_enabled(false)
		_hud.show_pause_menu(_map_definition.display_name)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_resume_drive()

func _recover_from_pause() -> void:
	_map_open = false
	_vehicle.reset_to_safe_position()
	_resume_drive()

func _return_to_main_menu() -> void:
	_map_open = false
	_map_selector_open = false
	get_tree().paused = false
	_playing = false
	_vehicle.set_player_input_enabled(false)
	_vehicle.freeze = true
	var save_error := _save_game()
	if save_error != OK:
		push_warning("Could not save before returning to the main menu: %s" % error_string(save_error))
	_hud.show_main_menu(_map_definition.display_name)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _saved_vehicle_transform() -> Transform3D:
	var default_transform := _world.get_default_spawn_transform()
	var position_variant: Variant = _profile.get("position", default_transform.origin)
	var rotation_variant: Variant = _profile.get("rotation", Vector3.ZERO)
	var saved_position := default_transform.origin
	var saved_yaw := default_transform.basis.get_euler().y
	if position_variant is Vector3 and position_variant.is_finite():
		saved_position = position_variant
	if rotation_variant is Vector3 and rotation_variant.is_finite():
		if absf(rotation_variant.x) <= 0.65 and absf(rotation_variant.z) <= 0.65:
			saved_yaw = wrapf(rotation_variant.y, -PI, PI)
	return _world.get_safe_vehicle_spawn_transform(saved_position, saved_yaw)

func _apply_map_profile() -> void:
	_world.time_of_day = float(_profile.get("time", _world.time_of_day))
	_world.weather = String(_profile.get("weather", _world.weather))
	_world.set_conditions(_world.time_of_day, _world.weather)
	var saved_settings: Dictionary = _profile.get("settings", {})
	_hud.restore_settings(saved_settings, true)

func _capture_vehicle_transform() -> void:
	_profile["paint"] = _vehicle.paint_color.to_html(false)
	_profile["position"] = _vehicle.global_position
	_profile["rotation"] = _vehicle.global_rotation
	_profile["time"] = _world.time_of_day
	_profile["weather"] = _world.weather
	_profile["settings"] = _hud.get_settings()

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
	_capture_vehicle_transform()
	return _save_manager.save_state(_profile)

func _initial_map_id() -> StringName:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(MAP_ARGUMENT_PREFIX):
			var requested_id := StringName(argument.trim_prefix(MAP_ARGUMENT_PREFIX))
			if _map_definition_for(requested_id) != null:
				return requested_id
			push_warning("Unknown urban_riding map id: %s" % requested_id)
	var selection := ConfigFile.new()
	if selection.load(MAP_SELECTION_PATH) == OK:
		var saved_id := StringName(String(selection.get_value("selection", "active_map", "port_aster")))
		if _map_definition_for(saved_id) != null:
			return saved_id
	return &"port_aster"

func _capture_spawn_transform(arguments: PackedStringArray) -> Transform3D:
	for argument in arguments:
		if not argument.begins_with(CAPTURE_START_PREFIX):
			continue
		var index_text := argument.trim_prefix(CAPTURE_START_PREFIX)
		if not index_text.is_valid_int():
			push_warning("Ignoring invalid urban_riding capture start: %s" % index_text)
			return _world.get_default_spawn_transform()
		var starts := _world.get_start_locations()
		var index := int(index_text)
		if index < 0 or index >= starts.size():
			push_warning("Capture start %d is outside this map's start list." % index)
			return _world.get_default_spawn_transform()
		var start_transform: Variant = starts[index].get("transform")
		if start_transform is Transform3D:
			return start_transform
		push_warning("Capture start %d has no valid transform." % index)
		return _world.get_default_spawn_transform()
	return _world.get_default_spawn_transform()

func _map_definition_for(map_id: StringName) -> MapDefinition:
	for definition in MAP_DEFINITIONS:
		if definition.id == map_id:
			return definition
	return null

func _new_map_world(definition: MapDefinition) -> MapWorld:
	if definition.world_script == null:
		push_error("Map %s has no world script." % definition.id)
		return null
	var world := definition.world_script.new() as MapWorld
	if world == null:
		push_error("Map %s world script must extend MapWorld." % definition.id)
		return null
	world.name = _world_node_name(definition.id)
	world.add_to_group(ACTIVE_WORLD_GROUP)
	return world

func _world_node_name(map_id: StringName) -> String:
	if map_id == &"port_aster":
		return "PortAsterWorld"
	if map_id == &"hatirjheel_dhaka":
		return "HatirjheelWorld"
	return "MapWorld_%s" % String(map_id)

func _save_manager_for(definition: MapDefinition) -> SaveManager:
	if definition.id == &"port_aster":
		return SaveManager.new()
	return SaveManager.new("user://profiles/%s.cfg" % String(definition.id))

func _map_options() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for definition in MAP_DEFINITIONS:
		options.append({
			"id": String(definition.id),
			"name": definition.display_name,
		})
	return options

func _save_active_map_selection() -> void:
	var selection := ConfigFile.new()
	selection.set_value("selection", "active_map", String(_active_map_id))
	var error := selection.save(MAP_SELECTION_PATH)
	if error != OK:
		push_warning("Could not save urban_riding map selection: %s" % error_string(error))

func _switch_map(map_id: StringName) -> void:
	if _map_switch_pending:
		return
	var next_definition := _map_definition_for(map_id)
	if next_definition == null:
		push_warning("Cannot switch to unknown urban_riding map: %s" % map_id)
		return
	if next_definition.id == _active_map_id:
		_close_map_selector()
		return
	if _playing:
		var save_error := _save_game()
		if save_error != OK:
			push_warning("Could not save %s before switching maps: %s" % [
				_map_definition.display_name,
				error_string(save_error),
			])
			return
	var next_world := _new_map_world(next_definition)
	if next_world == null:
		return
	_map_switch_pending = true
	_vehicle.set_player_input_enabled(false)
	_vehicle.freeze = true
	_vehicle.linear_velocity = Vector3.ZERO
	_vehicle.angular_velocity = Vector3.ZERO
	_world.follow_target = null
	_world.remove_from_group(ACTIVE_WORLD_GROUP)
	remove_child(_world)
	_world.queue_free()
	await get_tree().process_frame

	_map_definition = next_definition
	_active_map_id = next_definition.id
	_hud.set_map_attribution(_active_map_id)
	_save_manager = _save_manager_for(next_definition)
	_profile = _save_manager.load_state()
	_world = next_world
	add_child(_world)
	_world.follow_target = _vehicle
	_vehicle.global_transform = _saved_vehicle_transform()
	_vehicle.set_paint(Color(String(_profile.get("paint", "#587f78"))))
	_camera.reset_orbit()
	_restoring_profile = true
	_apply_map_profile()
	_restoring_profile = false
	_save_active_map_selection()
	_map_selector_open = false
	_map_switch_pending = false
	if _map_selector_was_paused:
		_playing = true
		get_tree().paused = true
		_vehicle.freeze = true
		_hud.show_pause_menu(_map_definition.display_name)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_playing = false
		get_tree().paused = false
		_vehicle.freeze = true
		_hud.show_main_menu(_map_definition.display_name)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _toggle_fullscreen() -> void:
	var fullscreen := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN
	)

func _capture_gameplay() -> void:
	var directory := ProjectSettings.globalize_path("res://artifacts/screenshots")
	DirAccess.make_dir_recursive_absolute(directory)
	var path := directory.path_join(_map_definition.capture_filename)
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
	_add_key_action("map_select", KEY_TAB)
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

