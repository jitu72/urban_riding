extends SceneTree

const PROFILE_DIRECTORY := "user://urban_riding_multimap_tests"
const PORT_PROFILE_PATH := PROFILE_DIRECTORY + "/port_aster.cfg"
const HATIRJHEEL_PROFILE_PATH := PROFILE_DIRECTORY + "/hatirjheel_dhaka.cfg"
const SELECTION_PATH := "user://urban_riding_map_selection.cfg"

var _had_selection := false
var _selection_bytes := PackedByteArray()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_preserve_selection()
	_remove_test_profiles()
	if not _test_independent_profiles():
		return

	var scene := load("res://scenes/main.tscn") as PackedScene
	if not _expect(scene != null, "The main scene must load for map integration testing."):
		return
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	if not _expect(is_instance_valid(game.get_node_or_null("AsterC100")), "The shared vehicle must be created."):
		return
	var port_definition := load("res://resources/maps/port_aster.tres") as MapDefinition
	var hatirjheel_definition := load("res://resources/maps/hatirjheel_dhaka.tres") as MapDefinition
	var port_save_manager := game.call("_save_manager_for", port_definition) as SaveManager
	var hatirjheel_save_manager := game.call("_save_manager_for", hatirjheel_definition) as SaveManager
	if not _expect(
		port_save_manager.save_path == SaveManager.SAVE_PATH
		and hatirjheel_save_manager.save_path == "user://profiles/hatirjheel_dhaka.cfg",
		"The live map registry must use independent profile paths while preserving Port Aster's legacy profile."
	):
		return
	if String(game.get("_active_map_id")) != "port_aster":
		if not await _switch_map(game, &"port_aster"):
			return
	if not _expect(String(game.get("_active_map_id")) == "port_aster", "Port Aster must load through the shared map selector."):
		return
	if not _expect(InputMap.has_action("map_select"), "The map-selection input action must be registered."):
		return

	var port_world := game.get_node("PortAsterWorld") as MapWorld
	var port_vehicle := game.get_node("AsterC100") as VehicleController
	if not await _drive_map(game, port_world, port_vehicle, "Port Aster"):
		return

	if not await _switch_map(game, &"hatirjheel_dhaka"):
		return
	var hatirjheel := game.get_node("HatirjheelWorld") as HatirjheelWorldGenerator
	if not _expect(
		hatirjheel != null
		and hatirjheel.road_graph.size() >= 1500
		and hatirjheel.generated_building_count >= 30000,
		"Hatirjheel must build its imported road network and building footprints."
	):
		return
	var capture_start:Transform3D=game.call("_capture_spawn_transform",PackedStringArray(["--capture-start=4"]))
	var hatirjheel_starts:=hatirjheel.get_start_locations()
	if not _expect(
		capture_start.origin==hatirjheel_starts[4]["transform"].origin,
		"Capture start selection must use the active map's documented start locations."
	):
		return
	var hud := game.get_node("DrivingHud") as DrivingHud
	if not _expect(hud._attribution_label.visible, "Hatirjheel gameplay must display OSM attribution."):
		return
	if not await _verify_bridge_collision(hatirjheel):
		return
	var traffic_before := hatirjheel.get_traffic_test_data()
	if not _expect(
		traffic_before.size() == 3
		and traffic_before.any(func(actor: Dictionary) -> bool: return actor["name"] == "CNG AUTO-RICKSHAW")
		and traffic_before.any(func(actor: Dictionary) -> bool: return actor["name"] == "CYCLE RICKSHAW")
		and traffic_before.any(func(actor: Dictionary) -> bool: return actor["name"] == "CITY BUS"),
		"Hatirjheel must spawn CNG, cycle-rickshaw, and bus traffic on mapped roads."
	):
		return
	await create_timer(0.6).timeout
	var traffic_after := hatirjheel.get_traffic_test_data()
	var traffic_moved := true
	for index in range(traffic_before.size()):
		traffic_moved = traffic_moved and traffic_before[index]["position"].distance_to(traffic_after[index]["position"]) > 1.0
	if not _expect(traffic_moved, "All three local traffic actors must advance along their routes."):
		return
	print("PASS: CNG, cycle-rickshaw, and bus actors move on mapped left-hand lanes.")
	var hatirjheel_vehicle := game.get_node("AsterC100") as VehicleController
	if not await _drive_map(game, hatirjheel, hatirjheel_vehicle, "Hatirjheel"):
		return

	if not await _switch_map(game, &"port_aster"):
		return
	if not _expect(not hud._attribution_label.visible, "Port Aster must not retain Hatirjheel-only attribution."):
		return
	if not await _switch_map(game, &"hatirjheel_dhaka"):
		return
	if not await _switch_map(game, &"port_aster"):
		return
	print("PASS: both maps load, drive, and survive four repeated runtime switches.")

	game._save_manager = SaveManager.new(PORT_PROFILE_PATH)
	game._profile = {}
	game.call("_begin_drive")
	game.call("_open_pause")
	game.call("_open_map_selector")
	if not await _switch_map(game, &"hatirjheel_dhaka"):
		return
	if not _expect(
		game.get_tree().paused
		and game.get("_playing")
		and hud._page_layer.visible,
		"Switching maps from a paused selector must preserve the pause state."
	):
		return
	game.call("_resume_drive")
	game.set("_playing", false)
	if not await _switch_map(game, &"port_aster"):
		return
	print("PASS: map switching from a paused selector restores a paused, resumable drive.")

	_remove_test_profiles()
	_restore_selection()
	print("PASS: isolated map profiles cleaned up and the user's map selection restored.")
	quit(0)

func _test_independent_profiles() -> bool:
	var port_manager := SaveManager.new(PORT_PROFILE_PATH)
	var hatirjheel_manager := SaveManager.new(HATIRJHEEL_PROFILE_PATH)
	var port_state := {
		"schema": SaveManager.CURRENT_SCHEMA,
		"position": Vector3(12.0, 0.82, 34.0),
		"rotation": Vector3.ZERO,
		"paint": "#587f78",
		"time": 8.5,
		"weather": "CLEAR",
		"settings": SaveManager.DEFAULT_SETTINGS.duplicate(true),
	}
	var hatirjheel_state := {
		"schema": SaveManager.CURRENT_SCHEMA,
		"position": Vector3(-511.0, 0.82, -270.0),
		"rotation": Vector3(0.0, 0.7, 0.0),
		"paint": "#d2b64b",
		"time": 21.0,
		"weather": "RAIN",
		"settings": SaveManager.DEFAULT_SETTINGS.duplicate(true),
	}
	hatirjheel_state["settings"]["volume"] = 0.25
	hatirjheel_state["settings"]["metric"] = false
	if not _expect(port_manager.save_state(port_state) == OK, "Port Aster's isolated profile must save."):
		return false
	if not _expect(hatirjheel_manager.save_state(hatirjheel_state) == OK, "Hatirjheel's isolated profile must save."):
		return false
	var port_loaded := port_manager.load_state()
	var hatirjheel_loaded := hatirjheel_manager.load_state()
	if not _expect(
		port_loaded["position"] == port_state["position"]
		and port_loaded["paint"] == port_state["paint"]
		and port_loaded["time"] == port_state["time"]
		and port_loaded["weather"] == port_state["weather"]
		and hatirjheel_loaded["position"] == hatirjheel_state["position"]
		and hatirjheel_loaded["paint"] == hatirjheel_state["paint"]
		and hatirjheel_loaded["time"] == hatirjheel_state["time"]
		and hatirjheel_loaded["weather"] == hatirjheel_state["weather"]
		and port_loaded["settings"]["metric"] == true
		and hatirjheel_loaded["settings"]["metric"] == false
		and hatirjheel_loaded["settings"]["volume"] == 0.25
		and port_manager.save_path != hatirjheel_manager.save_path,
		"Map-specific save paths must retain independent transforms, paint, time, and weather."
	):
		return false
	var port_definition := load("res://resources/maps/port_aster.tres") as MapDefinition
	var hatirjheel_definition := load("res://resources/maps/hatirjheel_dhaka.tres") as MapDefinition
	var main_script := load("res://scripts/core/main.gd") as Script
	if not _expect(
		port_definition != null
		and hatirjheel_definition != null
		and main_script != null,
		"Both map definitions and the shared main script must load."
	):
		return false
	print("PASS: isolated save files retain separate positions, paint, time, weather, and settings.")
	return true

func _drive_map(game: Node, world: MapWorld, vehicle: VehicleController, map_name: String) -> bool:
	vehicle.global_transform = world.get_default_spawn_transform()
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	game.call("_begin_drive")
	vehicle.set_test_controls(1.0, 0.0, 0.0, false)
	await create_timer(1.5).timeout
	var distance := vehicle.global_position.distance_to(world.get_default_spawn_transform().origin)
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)
	game.set("_playing", false)
	if not _expect(distance > 2.0, "%s must support actual vehicle movement; traveled %.2f m." % [map_name, distance]):
		return false
	print("PASS: %s vehicle drove %.1f m." % [map_name, distance])
	return true

func _verify_bridge_collision(world: HatirjheelWorldGenerator) -> bool:
	var modhubag: Dictionary = {}
	for feature in world.get_bridge_test_data():
		if "modhubag" in String(feature["name"]).to_lower():
			modhubag = feature
			break
	if not _expect(
		not modhubag.is_empty() and float(modhubag["deck_height"]) > 1.0,
		"A named Modhubag bridge must have a raised, graded road profile."
	):
		return false
	await physics_frame
	var center: Vector3 = modhubag["center_position"]
	var query := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 5.0, center - Vector3.UP * 2.0)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	if not _expect(
		not hit.is_empty()
		and is_instance_valid(hit.get("collider") as Node)
		and (hit["collider"] as Node).name.begins_with("BridgeDeck_"),
		"The named bridge's elevated deck must have matching collision."
	):
		return false
	print("PASS: Modhubag bridge elevation %.2f m has matching road collision." % float(modhubag["deck_height"]))
	return true

func _switch_map(game: Node, map_id: StringName) -> bool:
	game.call("_switch_map", map_id)
	for _frame in range(120):
		await process_frame
		if not bool(game.get("_map_switch_pending")):
			return _expect(
				String(game.get("_active_map_id")) == String(map_id),
				"Runtime map switch must activate %s." % map_id
			)
	return _expect(false, "Runtime map switch to %s must finish within two seconds." % map_id)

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
			push_error("Could not restore the user's urban_riding map selection.")
			return
		file.store_buffer(_selection_bytes)
	elif FileAccess.file_exists(path):
		var error := DirAccess.remove_absolute(path)
		if error != OK:
			push_error("Could not remove the temporary urban_riding map selection: %s" % error_string(error))

func _remove_test_profiles() -> void:
	var directory := ProjectSettings.globalize_path(PROFILE_DIRECTORY)
	DirAccess.make_dir_recursive_absolute(directory)
	for relative_path in [
		PORT_PROFILE_PATH,
		PORT_PROFILE_PATH + ".tmp",
		PORT_PROFILE_PATH + ".bak",
		PORT_PROFILE_PATH + ".bak.tmp",
		HATIRJHEEL_PROFILE_PATH,
		HATIRJHEEL_PROFILE_PATH + ".tmp",
		HATIRJHEEL_PROFILE_PATH + ".bak",
		HATIRJHEEL_PROFILE_PATH + ".bak.tmp",
	]:
		var absolute_path := ProjectSettings.globalize_path(relative_path)
		if FileAccess.file_exists(absolute_path):
			var error := DirAccess.remove_absolute(absolute_path)
			if error != OK:
				push_error("Could not clean isolated map profile %s: %s" % [relative_path, error_string(error)])

func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error("FAIL: " + message)
	_remove_test_profiles()
	_restore_selection()
	quit(1)
	return false
