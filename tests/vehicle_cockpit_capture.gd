extends SceneTree

const CAPTURE_DIRECTORY := "res://artifacts/screenshots/vehicle_overhaul"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var vehicle := scene.get_node("AsterC100") as VehicleController
	var camera := scene.get_node("DrivingCamera") as VehicleCamera
	var visuals := vehicle.get_node("VehicleVisuals") as VehicleVisuals
	scene.call("_begin_drive")
	vehicle.set_test_controls(0.0, 0.0, 0.0, false)

	var windshield := visuals.get_node("RakedWindshield") as MeshInstance3D
	var glass := windshield.material_override as StandardMaterial3D
	if glass.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or glass.albedo_color.a >= 0.4:
		push_error("Cockpit windshield must use translucent alpha glass.")
		quit(1)
		return
	if not visuals.has_node("SteeringWheel") or not visuals.has_node("SpeedDisplay") or not visuals.has_node("RpmDisplay") or not visuals.has_node("DriverEye"):
		push_error("Cockpit must include a driver-eye anchor, steering wheel, and live instrument displays.")
		quit(1)
		return

	camera.camera_mode = 3
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	if not _capture("01_cockpit_stationary.png"):
		quit(1)
		return

	camera.camera_mode = 0
	vehicle.set_test_controls(0.65, 0.0, 0.0, false)
	await create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	if not _capture("02_external_driving.png"):
		quit(1)
		return

	camera.camera_mode = 3
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	if not _capture("03_cockpit_driving.png"):
		quit(1)
		return

	vehicle.set_test_controls(0.0, 1.0, 0.0, false)
	var reverse_timeout := 9.0
	while vehicle._signed_speed() >= -2.0 and reverse_timeout > 0.0:
		await physics_frame
		reverse_timeout -= 1.0 / float(Engine.physics_ticks_per_second)
	await process_frame
	if vehicle.get_transmission_state_name() != "REVERSE" or not camera._reverse_camera:
		push_error("Cockpit reverse view mismatch: gear=%s speed=%.2f m/s camera_reverse=%s." % [
			vehicle.get_transmission_state_name(),
			vehicle._signed_speed(),
			str(camera._reverse_camera),
		])
		quit(1)
		return
	await RenderingServer.frame_post_draw
	if not _capture("04_cockpit_reverse.png"):
		quit(1)
		return

	print("Captured translucent cockpit and rendered driving views.")
	quit(0)

func _capture(file_name: String) -> bool:
	var directory := ProjectSettings.globalize_path(CAPTURE_DIRECTORY)
	DirAccess.make_dir_recursive_absolute(directory)
	var image := get_root().get_viewport().get_texture().get_image()
	var error := image.save_png(directory.path_join(file_name))
	if error != OK:
		push_error("Could not save gameplay capture: %s" % error_string(error))
		return false
	print("Captured %s (%dx%d)." % [file_name, image.get_width(), image.get_height()])
	return true
