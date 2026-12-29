extends Node3D

const START_DRIVING_ARG := "--start-driving"
const DRIVE_TEST_ARG := "--drive-test"
const CAPTURE_ARG := "--capture"
const MAP_ARGUMENT_PREFIX := "--map="
const CAPTURE_START_PREFIX := "--capture-start="
const MAP_SELECTION_PATH := "user://urban_riding_map_selection.cfg"
const SHARED_SETTINGS_PATH := "user://urban_riding_settings.cfg"
const ACTIVE_WORLD_GROUP := "active_map_world"
const MAP_DEFINITIONS: Array[MapDefinition] = [
	preload("res://resources/maps/port_aster.tres"),
	preload("res://resources/maps/hatirjheel_dhaka.tres"),
	preload("res://resources/maps/tideway_keys.tres"),
	preload("res://resources/maps/liberty_city.tres"),
]

signal map_loading_started(id: StringName)
signal loading_progress_changed(stage: String, fraction: float)
signal map_loaded(id: StringName)
signal map_unloaded(id: StringName)
signal map_loading_failed(id: StringName, message: String)
signal active_map_changed(id: StringName)

var _map_definitions: Array[MapDefinition] = []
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
var _debug_accumulator := 0.0
var _physics_debug_visible := false
var _capture_frame_times: Array[float] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_install_input_map()
	_register_map_definitions()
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
	if _world == null and _active_map_id != &"port_aster":
		push_warning("Falling back to Port Aster after a failed map load.")
		_active_map_id = &"port_aster"
		_map_definition = _map_definition_for(_active_map_id)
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
	_vehicle.process_mode = Node.PROCESS_MODE_PAUSABLE
	_vehicle.name = "AsterC100"
	_vehicle.transform = _saved_vehicle_transform()
	_world.prepare_spawn(_vehicle.position)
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
	_hud.drive_requested.connect(_start_selection)
	_hud.action_requested.connect(_on_hud_action)
	_hud.paint_requested.connect(_vehicle.set_paint)
	_hud.settings_requested.connect(_on_settings_changed)
	_hud.set_map_attribution(_active_map_id)
	_vehicle.telemetry_changed.connect(_hud.set_telemetry)
	_world.follow_target = _vehicle
	_apply_map_profile()
	_restoring_profile = false
	_show_main_menu()
	active_map_changed.emit(_active_map_id)
	map_loaded.emit(_active_map_id)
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

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _playing and not _map_switch_pending:
		_save_game()

func _process(delta: float) -> void:
	if _map_switch_pending or not is_instance_valid(_vehicle):
		return
	_time_accumulator += delta
	_debug_accumulator += delta
	if _time_accumulator >= 0.15:
		_time_accumulator = 0.0
		_hud.set_location(_map_definition.display_name + "  /  " + _world.district_at(_vehicle.global_position), _world.time_of_day, _world.weather)
	if _playing and not get_tree().paused:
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

func _physics_process(delta: float) -> void:
	if not _map_switch_pending and _playing and _world is TidewayKeysWorld:
		_update_runway_sprint(delta)

func _unhandled_input(event: InputEvent) -> void:
	if _map_switch_pending:
		return
	if _playing and event is InputEventKey and event.pressed and event.keycode in [KEY_EQUAL, KEY_MINUS]:
		_hud.zoom_map(1.25 if event.keycode == KEY_EQUAL else 0.8)
		return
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
			_place_vehicle(starts[start_index]["transform"])
			_profile["spawn_location"] = String(starts[start_index]["name"])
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
			_show_main_menu()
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
	if _map_switch_pending:
		return
	if action.begins_with("switch_map:"):
		_switch_map(StringName(action.trim_prefix("switch_map:")))
		return
	if action.begins_with("spawn:"):
		var spawn_index_text := action.trim_prefix("spawn:")
		if spawn_index_text.is_valid_int():
			_select_spawn(int(spawn_index_text))
		return
	match action:
		"free_drive":
			_begin_drive()
		"spawn_select":
			_hud.show_spawn_selector(_world.get_start_locations(), _profile.get("spawn_location", ""))
		"garage":
			_hud.show_garage()
		"settings":
			_hud.show_settings()
		"credits":
			_hud.show_credits()
		"exit":
			if not _playing or _save_game() == OK:
				get_tree().quit()
			else:
				_hud.set_saved("SAVE FAILED")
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
		"runway_sprint":
			_begin_runway_sprint()
		"save":
			var save_error := _save_game()
			_hud.set_saved("DRIVE SAVED" if save_error == OK else "SAVE FAILED")
		"back":
			if _playing:
				_show_pause_menu()
			else:
				_show_main_menu()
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
	if get_window().has_focus() and not OS.get_cmdline_user_args().has("--no-mouse-grab"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _resume_drive() -> void:
	_begin_drive()

func _open_pause() -> void:
	if _playing and not _map_open:
		get_tree().paused = true
		_vehicle.set_player_input_enabled(false)
		_show_pause_menu()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _show_pause_menu() -> void:
	_hud.show_pause_menu(
		_map_definition.display_name,
		_world is TidewayKeysWorld
	)

func _show_main_menu() -> void:
	_hud.show_main_menu(
		_map_definition.display_name,
		_world is TidewayKeysWorld
	)

func _open_map_selector() -> void:
	if _map_selector_open or _map_open:
		return
	_map_selector_was_paused = _playing
	if _playing:
		get_tree().paused = true
		_vehicle.set_player_input_enabled(false)
	_map_selector_open = true
	_hud.show_map_selector(_map_options(), _active_map_id, _map_selector_was_paused)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_map_selector() -> void:
	if not _map_selector_open:
		return
	_map_selector_open = false
	if _map_selector_was_paused:
		_show_pause_menu()
		get_tree().paused = true
		_vehicle.set_player_input_enabled(false)
	else:
		_show_main_menu()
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
		_map_definition.map_atlas if _map_definition.map_atlas != null else _world.get_map_atlas(),
		_map_definition.spawn_positions
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_map() -> void:
	if not _map_open:
		return
	_map_open = false
	if _map_was_paused:
		get_tree().paused = true
		_vehicle.set_player_input_enabled(false)
		_show_pause_menu()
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
	_show_main_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _saved_vehicle_transform() -> Transform3D:
	var default_transform := _world.get_default_spawn_transform()
	if not _profile.has("position"):
		var saved_spawn := String(_profile.get("spawn_location", ""))
		for start in _world.get_start_locations():
			if String(start["name"]) == saved_spawn:
				var start_transform: Transform3D = start["transform"]
				return _world.get_safe_vehicle_spawn_transform(
					start_transform.origin,
					start_transform.basis.get_euler().y
				)
	var position_variant: Variant = _profile.get("position", default_transform.origin)
	var rotation_variant: Variant = _profile.get("rotation", default_transform.basis.get_euler())
	var saved_position := default_transform.origin
	var saved_yaw := default_transform.basis.get_euler().y
	if position_variant is Vector3 and position_variant.is_finite():
		saved_position = position_variant
	if rotation_variant is Vector3 and rotation_variant.is_finite():
		if absf(rotation_variant.x) <= 0.65 and absf(rotation_variant.z) <= 0.65:
			saved_yaw = wrapf(rotation_variant.y, -PI, PI)
	return _world.get_safe_vehicle_spawn_transform(saved_position, saved_yaw)

func _apply_map_profile() -> void:
	_world.time_of_day = float(_profile.get("time", _map_definition.default_hour))
	_world.weather = String(_profile.get("weather", _map_definition.default_weather))
	_world.set_conditions(_world.time_of_day, _world.weather)
	var saved_settings := _load_shared_settings()
	if saved_settings.is_empty():
		var legacy_settings: Variant = _profile.get("settings", {})
		if legacy_settings is Dictionary:
			saved_settings = legacy_settings
	_hud.restore_settings(saved_settings, true)

func _capture_vehicle_transform() -> void:
	_profile["district"] = _world.district_at(_vehicle.global_position)
	_profile["paint"] = _vehicle.paint_color.to_html(false)
	_profile["position"] = _vehicle.global_position
	_profile["rotation"] = _vehicle.global_rotation
	_profile["time"] = _world.time_of_day
	_profile["weather"] = _world.weather
	_profile["settings"] = _hud.get_settings()

func _on_settings_changed(settings: Dictionary) -> void:
	var dimensions := String(settings.resolution).split(" x ")
	var resolution := Vector2i(int(dimensions[0]), int(dimensions[1]))
	var quality := String(settings.get("quality", "Medium"))
	var sun := _world.get_node_or_null("SunAndMoon") as DirectionalLight3D
	if sun:
		sun.shadow_enabled = settings.shadows if quality == "Custom" else quality != "Low"
		sun.directional_shadow_max_distance = 220.0 if quality == "High" else 145.0
	var far_view: bool = settings.far_view if quality == "Custom" else quality != "Low"
	_camera._camera.far = 1500.0 if far_view else 450.0
	var window := get_window()
	var desired := Window.MODE_FULLSCREEN if settings.fullscreen else Window.MODE_WINDOWED
	if window.mode != desired:
		window.mode = desired
	if not settings.fullscreen and window.size != resolution:
		window.size = resolution
	var master_volume := clampf(float(settings["volume"]), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
	AudioServer.set_bus_mute(0, is_zero_approx(master_volume))
	_world.cycle_enabled = bool(settings["cycle"])
	_camera.camera_shake = bool(settings["shake"])
	_profile["settings"] = settings.duplicate(true)
	if not _restoring_profile:
		var save_error := _save_manager.save_state(_profile)
		if save_error != OK:
			push_warning("Could not persist urban_riding settings: %s" % error_string(save_error))
		var config := ConfigFile.new()
		config.set_value("settings", "values", settings.duplicate(true))
		var settings_error := config.save(SHARED_SETTINGS_PATH)
		if settings_error != OK:
			push_warning("Could not persist shared urban_riding settings: %s" % error_string(settings_error))

func _load_shared_settings() -> Dictionary:
	var config := ConfigFile.new()
	var load_error := config.load(SHARED_SETTINGS_PATH)
	if load_error == OK:
		var value: Variant = config.get_value("settings", "values", {})
		if value is Dictionary:
			return value
		push_warning("Shared urban_riding settings are invalid; using the selected map's saved settings.")
	elif load_error != ERR_FILE_NOT_FOUND:
		push_warning("Could not read shared urban_riding settings: %s" % error_string(load_error))
	return {}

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
	for definition in _map_definitions:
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
	if not definition.validate_files() or not world.configure(definition):
		world.free()
		push_error("Map %s failed validation; the active map was not changed." % definition.id)
		return null
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.name = _world_node_name(definition.id)
	world.add_to_group(ACTIVE_WORLD_GROUP)
	return world

func _register_map_definitions() -> void:
	_map_definitions.clear()
	for definition in MAP_DEFINITIONS:
		if not register_map(definition):
			push_warning("Skipping missing or invalid map %s. See docs/MAP_SYSTEM.md" % definition.id)

func register_map(definition: MapDefinition) -> bool:
	if _map_definition_for(definition.id) != null or not definition.prepare():
		return false
	_map_definitions.append(definition)
	return true

func get_available_maps() -> Array[MapDefinition]:
	return _map_definitions.duplicate()

func get_current_map() -> MapDefinition:
	return _map_definition

func reload_map() -> void:
	await _switch_map(_active_map_id, {}, true)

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
	for definition in _map_definitions:
		var profile := _profile if definition == _map_definition else _save_manager_for(definition).load_state()
		options.append({
			"positions": definition.spawn_positions,
			"last": profile.get("district", profile.get("spawn_location", "Unvisited")),
			"selected": profile.get("spawn_location", ""),
			"id": String(definition.id),
			"name": definition.display_name,
			"description": definition.description,
			"environment": definition.environment_type,
			"bounds": definition.map_bounds,
			"atlas": definition.map_atlas,
			"spawns": definition.spawn_names,
			"activities": definition.activity_names,
		})
	return options

func _select_spawn(index: int) -> void:
	var starts := _world.get_start_locations()
	if index < 0 or index >= starts.size():
		push_warning("Ignoring invalid spawn index %d for %s." % [index, _map_definition.display_name])
		return
	var start: Dictionary = starts[index]
	var transform: Transform3D = start["transform"]
	_place_vehicle(transform)
	_vehicle.linear_velocity = Vector3.ZERO
	_vehicle.angular_velocity = Vector3.ZERO
	_profile["spawn_location"] = String(start["name"])
	if _playing:
		_show_pause_menu()
	else:
		_begin_drive()
	_hud.set_saved(String(start["name"]))

func _begin_runway_sprint() -> void:
	if not _world is TidewayKeysWorld:
		return
	var starts := _world.get_start_locations()
	for start in starts:
		if String(start["name"]) == "Runway 36":
			var transform: Transform3D = start["transform"]
			_place_vehicle(transform)
			_vehicle.linear_velocity = Vector3.ZERO
			_vehicle.angular_velocity = Vector3.ZERO
			_profile["spawn_location"] = "Runway 36"
			_runway_elapsed = -1.0
			_runway_prior_z = transform.origin.z
			_resume_drive()
			_hud.set_saved("RUNWAY 36  /  1 KM SPRINT")
			return

var _runway_elapsed := -1.0
var _runway_prior_z := 0.0

func _update_runway_sprint(delta: float) -> void:
	if not _playing or get_tree().paused:
		return
	var position := _vehicle.global_position
	if absf(position.x - 1190.0) > 14.2 or position.z > 550.0 or absf(position.z - _runway_prior_z) > 30.0:
		_runway_elapsed = -1.0
	elif _runway_elapsed < 0.0 and _runway_prior_z > 500.0 and position.z <= 500.0:
		_runway_elapsed = 0.0
		_hud.set_saved("RUNWAY 36  /  1 KM SPRINT")
	elif _runway_elapsed >= 0.0 and position.z <= -500.0:
		var best := minf(float(_profile.get("tideway_runway_best", INF)), _runway_elapsed)
		_profile["tideway_runway_best"] = best
		_save_game()
		_hud.set_saved("1 KM  %.2f s  /  BEST %.2f s" % [_runway_elapsed, best])
		_runway_elapsed = -1.0
	elif _runway_elapsed >= 0.0:
		_runway_elapsed += delta
	_runway_prior_z = position.z

func _save_active_map_selection() -> void:
	var selection := ConfigFile.new()
	selection.set_value("selection", "active_map", String(_active_map_id))
	var error := selection.save(MAP_SELECTION_PATH)
	if error != OK:
		push_warning("Could not save urban_riding map selection: %s" % error_string(error))

func _place_vehicle(target: Transform3D) -> void:
	_runway_elapsed = -1.0
	_runway_prior_z = target.origin.z
	_world.prepare_spawn(target.origin)
	if get_tree().paused:
		_vehicle.freeze = true
	_vehicle.reset_to_transform(target)
	_camera.reset_orbit()

func _start_selection(id: StringName, index: int, hour: int, weather: String) -> void:
	_switch_map(id, {"index": index, "hour": hour, "weather": weather})

func _progress(title: String, stage: String, fraction: float) -> void:
	_hud.show_loading(title, stage, fraction)
	loading_progress_changed.emit(stage, fraction)

func _fail_switch(id: StringName, reason: String) -> void:
	push_warning(reason)
	_map_switch_pending = false
	_map_selector_open = true
	_hud.show_map_selector(_map_options(), _active_map_id, _map_selector_was_paused, reason)
	map_loading_failed.emit(id, reason)

func _switch_map(map_id: StringName, drive := {}, reload_world := false) -> void:
	if _map_switch_pending:
		return
	var next_definition := _map_definition_for(map_id)
	if map_id == _active_map_id and drive.is_empty() and not reload_world:
		_close_map_selector()
		return
	_map_selector_was_paused = _playing
	_vehicle.set_player_input_enabled(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if next_definition == null or not next_definition.validate_files():
		_fail_switch(map_id, "Missing or invalid map files for %s" % map_id)
		return
	if _playing and _save_game() != OK:
		_fail_switch(map_id, "Could not save the current drive. Check disk space.")
		return
	_map_switch_pending = true
	map_loading_started.emit(map_id)
	var title := next_definition.display_name
	_progress(title, "Checking map files", 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	if map_id != _active_map_id or reload_world:
		var next_world := _new_map_world(next_definition)
		if next_world == null:
			_fail_switch(map_id, "Cannot load %s. Check the installed map files." % title)
			return
		_vehicle.freeze = true
		_world.follow_target = null
		_world.remove_from_group(ACTIVE_WORLD_GROUP)
		_world.queue_free()
		await get_tree().process_frame
		map_unloaded.emit(_active_map_id)
		_progress(title, "Building roads and blocks", 0.33)
		await get_tree().process_frame
		_map_definition = next_definition
		_active_map_id = map_id
		_hud.set_map_attribution(map_id)
		_save_manager = _save_manager_for(next_definition)
		_profile = _save_manager.load_state()
		_world = next_world
		add_child(_world)
		await get_tree().process_frame
		_world.follow_target = _vehicle
		_vehicle.set_paint(Color(String(_profile.get("paint", "#587f78"))))
		_restoring_profile = true
		_apply_map_profile()
		_restoring_profile = false
	_vehicle.freeze = true
	_progress(title, "Preparing start location", 0.67)
	await get_tree().process_frame
	if drive.is_empty():
		_place_vehicle(_saved_vehicle_transform())
	else:
		var starts := _world.get_start_locations()
		var start := starts[clampi(drive.index, 0, starts.size() - 1)]
		_profile["spawn_location"] = start.name
		_place_vehicle(start.transform)
		_world.set_conditions(drive.hour if drive.hour >= 0 else _world.time_of_day,
			drive.weather if drive.weather != "" else _world.weather)
	_save_active_map_selection()
	_hud.set_map(_world.road_graph, _vehicle.position, -_vehicle.basis.z, _world.get_map_bounds(), _map_definition.map_atlas)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	_map_selector_open = false
	_map_switch_pending = false
	loading_progress_changed.emit("Ready", 1.0)
	if not drive.is_empty():
		_begin_drive()
	elif _map_selector_was_paused:
		_show_pause_menu()
	else:
		get_tree().paused = false
		_show_main_menu()
	active_map_changed.emit(map_id)
	map_loaded.emit(map_id)

func _toggle_fullscreen() -> void:
	var settings := _hud.get_settings()
	settings.fullscreen = get_window().mode != Window.MODE_FULLSCREEN
	_hud.restore_settings(settings)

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

