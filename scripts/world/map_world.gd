extends Node3D
class_name MapWorld

signal conditions_changed(time_hours: float, weather: String)

var road_graph: Array[PackedVector3Array] = []
var time_of_day := 16.4
var weather := "CLEAR"
var cycle_enabled := true
var cycle_speed := 1.0
var follow_target: Node3D
var map_definition: MapDefinition

func configure(definition: MapDefinition) -> bool:
	map_definition = definition
	if definition.has_ferris_wheel:
		var wheel := preload("res://scenes/landmarks/FerrisWheel.tscn").instantiate() as Node3D
		wheel.position = definition.wheel_position
		wheel.rotation.y = deg_to_rad(definition.wheel_yaw_degrees)
		add_child(wheel)
	return true

func get_map_bounds() -> Rect2:
	return Rect2(-600.0, -600.0, 1200.0, 1200.0)

func get_map_atlas() -> Texture2D:
	return map_definition.map_atlas if map_definition else null

func get_default_spawn_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.82, 7.0))

func get_safe_vehicle_spawn_transform(_requested_position: Vector3, _requested_yaw: float) -> Transform3D:
	return get_default_spawn_transform()

func get_start_locations() -> Array[Dictionary]:
	return [{"name": "CITY START", "transform": get_default_spawn_transform()}]

func district_at(_position: Vector3) -> String:
	return "CITY"

func in_water(_position: Vector3) -> bool:
	return not get_map_bounds().has_point(Vector2(_position.x, _position.z))

func get_world_debug_stats() -> String:
	return "MAP WORLD"

func set_debug_visualization(_enabled: bool) -> void:
	pass

func set_conditions(hours: float, new_weather: String) -> void:
	time_of_day = fposmod(hours, 24.0)
	weather = new_weather
	conditions_changed.emit(time_of_day, weather)

func cycle_weather() -> void:
	var conditions := ["CLEAR", "OVERCAST", "RAIN", "FOG"]
	var current_index := conditions.find(weather)
	set_conditions(time_of_day, conditions[(current_index + 1) % conditions.size()])

func cycle_time() -> void:
	set_conditions(time_of_day + 5.5, weather)

func prepare_spawn(position: Vector3) -> void:
	if has_method("_refresh"):
		call("_refresh", position)
