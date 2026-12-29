extends Resource
class_name MapDefinition

@export var id: StringName
@export var display_name: String
@export var world_script: Script
@export var map_bounds := Rect2(-600.0, -600.0, 1200.0, 1200.0)
@export var map_atlas: Texture2D
@export_multiline var description := ""
@export var environment_type := "URBAN"
@export var map_data_path := ""
@export var water_mask_path := ""
@export var spawn_names: PackedStringArray = []
@export var activity_names: PackedStringArray = []
@export var capture_filename := "urban_riding_gameplay.png"
@export var atlas_path := ""
@export var data_sha256 := ""
@export var water_sha256 := ""
@export var atlas_sha256 := ""
@export var recommended_quality := "Medium"
@export var default_hour := 16.4
@export var default_weather := "CLEAR"
@export var spawn_positions := PackedVector3Array()

func validate_files() -> bool:
	if id.is_empty() or not id.is_valid_identifier() or world_script == null or not map_bounds.has_area():
		return false
	for pair in [[map_data_path, data_sha256], [water_mask_path, water_sha256], [atlas_path, atlas_sha256]]:
		var path := String(pair[0])
		if path.is_empty():
			continue
		if not FileAccess.file_exists(path) and not ResourceLoader.exists(path):
			return false
		if pair[1] != "" and FileAccess.get_sha256(path) != pair[1]:
			return false
	return true

func prepare() -> bool:
	if not validate_files():
		return false
	if not atlas_path.is_empty():
		map_atlas = load(atlas_path) as Texture2D
		if map_atlas == null:
			return false
	if not data_sha256.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(map_data_path))
		if not data is Dictionary or not data.get("stops") is Array:
			return false
		spawn_names.clear()
		spawn_positions.clear()
		for stop in data.stops:
			spawn_names.append(stop[0])
			spawn_positions.append(Vector3(stop[1], 0.82, stop[2]))
	elif spawn_positions.is_empty():
		var preview := world_script.new() as MapWorld
		if preview == null:
			return false
		for start in preview.get_start_locations():
			spawn_positions.append(start.transform.origin)
		preview.free()
	return not spawn_names.is_empty() and spawn_names.size() == spawn_positions.size()

@export_group("Waterfront landmark")
@export var has_ferris_wheel := false
@export var wheel_position := Vector3.ZERO
@export var wheel_yaw_degrees := 0.0
