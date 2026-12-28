extends SceneTree

const PROFILE_DIRECTORY := "user://overhaul_tests"
const PROFILE_PATH := PROFILE_DIRECTORY + "/state_regression.cfg"
const TEMP_PATH := PROFILE_PATH + ".tmp"
const BACKUP_PATH := PROFILE_PATH + ".bak"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_remove_test_files()
	var manager := SaveManager.new(PROFILE_PATH, TEMP_PATH, BACKUP_PATH)
	var expected_position := Vector3(0.0, 0.82, 7.0)
	var expected_yaw := 1.1
	if not _expect(
		manager.save_state({
			"schema": SaveManager.CURRENT_SCHEMA,
			"position": expected_position,
			"rotation": Vector3(0.0, expected_yaw, 0.0),
			"paint": "#587f78",
			"time": 12.0,
			"weather": "CLEAR",
			"settings": SaveManager.DEFAULT_SETTINGS.duplicate(true),
		}) == OK,
		"Seeded test profile must save."
	):
		return

	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	game._save_manager = manager
	root.add_child(game)
	await process_frame
	var vehicle := game.get_node("AsterC100") as VehicleController
	if not _expect(
		absf(wrapf(vehicle.global_rotation.y - expected_yaw, -PI, PI)) < 0.02,
		"Saved vehicle yaw must be restored while retaining a safe upright road transform."
	):
		return
	print("PASS: saved orientation restored on the nearest valid road spawn.")

	game.call("_begin_drive")
	var debug_action := InputEventAction.new()
	debug_action.action = "debug_overlay"
	debug_action.pressed = true
	game.call("_unhandled_input", debug_action)
	game._process(0.36)
	var hud := game.get_node("DrivingHud") as DrivingHud
	if not _expect(
		hud.debug_visible
		and hud._debug_label.visible
		and hud._debug_label.text.contains("FPS")
		and hud._debug_label.text.contains("GEAR")
		and hud._debug_label.text.contains("RPM")
		and hud._debug_label.text.contains("GROUNDED WHEELS")
		and hud._debug_label.text.contains("POS")
		and hud._debug_label.text.contains("ACTIVE COLLISION CHUNKS")
		and hud._debug_label.text.contains("TRAFFIC 0"),
		"F3 must expose live performance, vehicle, world, chunk, and traffic information. Actual: %s" % hud._debug_label.text
	):
		return
	vehicle.freeze = true
	vehicle.global_position = Vector3(-300.0, 0.82, -230.0)
	game._process(0.36)
	if not _expect(hud._debug_label.text.contains("WESTBROOK"), "F3 district information must update after vehicle movement."):
		return
	vehicle.freeze = false
	print("PASS: F3 debug overlay updates and reports current district/world/vehicle state.")

	var telemetry_gears := PackedStringArray()
	vehicle.telemetry_changed.connect(func(_speed: float, _rpm: float, gear: String) -> void:
		telemetry_gears.append(gear)
	)
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	vehicle.transmission_state = VehicleController.TransmissionState.REVERSE
	vehicle._last_telemetry_gear = "1"
	vehicle._telemetry_elapsed = 0.0
	vehicle._physics_process(0.001)
	if not _expect(
		telemetry_gears == PackedStringArray(["R"])
		and (vehicle.get_node("VehicleVisuals/RpmDisplay") as Label3D).text.contains("R"),
		"Gear changes must update telemetry and cockpit instruments immediately."
	):
		return
	telemetry_gears.clear()
	vehicle._last_telemetry_gear = "R"
	vehicle._telemetry_elapsed = 0.0
	vehicle._physics_process(0.04)
	if not _expect(telemetry_gears.is_empty(), "Telemetry cadence must accumulate simulation delta."):
		return
	vehicle._physics_process(0.07)
	if not _expect(telemetry_gears == PackedStringArray(["R"]), "Telemetry must emit after its simulation-time interval."):
		return
	print("PASS: telemetry uses simulation delta and gear changes update immediately.")

	var camera := game.get_node("DrivingCamera") as VehicleCamera
	camera._yaw = 0.8
	camera._pitch = 0.0
	camera._camera_idle_time = 0.0
	camera._update_recenter(camera.recenter_delay * 0.5)
	if not _expect(is_equal_approx(camera._yaw, 0.8), "Camera recentering must respect its configurable idle delay."):
		return
	camera._update_recenter(camera.recenter_delay)
	if not _expect(absf(camera._yaw) < 0.05 and camera._pitch < -7.0, "Camera orbit must smoothly recenter after the idle delay."):
		return
	camera.camera_mode = 2
	camera._yaw = PI
	camera.cycle_camera()
	if not _expect(
		camera.camera_mode == 3 and absf(camera._yaw) <= deg_to_rad(camera.cockpit_yaw_limit_degrees),
		"Cockpit camera yaw must stay within its configured horizontal limit."
	):
		return
	print("PASS: camera recenters after delay and applies cockpit yaw limits.")

	game.call("_open_pause")
	if not _expect(
		game.get_tree().paused and not vehicle._player_input_enabled,
		"Pause must suspend physics and disable driving input."
	):
		return
	var world := game.get("_world") as MapWorld
	var expected_reset_transform := world.get_safe_vehicle_spawn_transform(
		vehicle.global_position,
		vehicle.global_rotation.y
	)
	game.call("_on_hud_action", "reset")
	if not _expect(
		not game.get_tree().paused and game._playing and vehicle._player_input_enabled and not hud._page_layer.visible,
		"Reset from pause must resume physics, gameplay input, and the HUD."
	):
		return
	for _step in range(4):
		await physics_frame
		if not vehicle._pending_reset:
			break
	if not _expect(
		vehicle.global_position.distance_to(expected_reset_transform.origin) < 0.1
		and vehicle.linear_velocity.length() < 0.1,
		"Pause reset must recover to the nearest map-safe spawn and clear vehicle velocity. Actual: %s, expected: %s, velocity %s, pending=%s, frozen=%s" % [
			vehicle.global_position,
			expected_reset_transform.origin,
			vehicle.linear_velocity,
			str(vehicle._pending_reset),
			str(vehicle.freeze),
		]
	):
		return
	print("PASS: pause-menu reset resumes gameplay and completes vehicle recovery.")

	game.call("_open_map")
	if not _expect(
		game.get_tree().paused and game._map_open and not vehicle._player_input_enabled and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
		"Map opened from driving must pause gameplay, disable driving input, and release the mouse."
	):
		return
	game.call("_close_map")
	if not _expect(
		not game.get_tree().paused and not game._map_open and vehicle._player_input_enabled and not hud._page_layer.visible,
		"Closing a driving map must restore the driving state."
	):
		return

	game.call("_open_pause")
	game.call("_open_map")
	if not _expect(game.get_tree().paused and game._map_was_paused, "Map opened from pause must remember the paused state."):
		return
	game.call("_close_map")
	if not _expect(
		game.get_tree().paused and not game._map_open and hud._page_layer.visible,
		"Closing a map opened from pause must return to the pause page without resuming."
	):
		return
	game.call("_resume_drive")
	print("PASS: full map preserves and restores driving and pause states.")

	var settings := hud.get_settings()
	settings["volume"] = 0.0
	settings["cycle"] = false
	game.call("_on_settings_changed", settings)
	var persisted := manager.load_state()
	if not _expect(
		persisted["settings"]["volume"] == 0.0
		and persisted["settings"]["cycle"] == false
		and AudioServer.is_bus_mute(0),
		"Settings changes must persist and zero master volume must be silent."
	):
		return
	_remove_test_files()
	print("PASS: settings persist immediately and zero volume mutes the master bus.")
	quit(0)

func _remove_test_files() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PROFILE_DIRECTORY))
	for path in [PROFILE_PATH, TEMP_PATH, BACKUP_PATH, BACKUP_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	quit(1)
	return false
