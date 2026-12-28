extends Resource
class_name MapDefinition

@export var id: StringName
@export var display_name: String
@export var world_script: Script
@export var map_bounds := Rect2(-600.0, -600.0, 1200.0, 1200.0)
@export var map_atlas: Texture2D
@export var capture_filename := "urban_riding_gameplay.png"
