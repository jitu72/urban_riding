# Adding a map

1. Implement a MapWorld subclass. Return the same bounds used by the definition.
   Configure and validate data before entering the scene tree. Build geometry
   in _ready, prepare nearby collisions in prepare_spawn and use follow_target
   for streaming. Avoid global state and standalone gameplay scripts.
2. Create an atlas with north up, matching the bounds. For a procedural map
   provide starts from get_start_locations before _ready, or explicitly
   set spawn_positions. Keep the first entry as the safe default.
3. Copy the example below into a new .tres file. Substitute your own world
   script, ID, dimensions, start and atlas. Add its preload once to
   MAP_DEFINITIONS in scripts/core/main.gd. Never reuse another profile ID.
4. Run the editor scan and tests/map_loading_test.gd. Extend the integration
   fixtures for the new starts, boundaries, activities and collision behavior.
   Record permissions and provenance before distributing any files.

This example uses existing project assets so it can be tried locally.

```ini
[gd_resource type="Resource" script_class="MapDefinition" load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/world/map_definition.gd" id="1"]
[ext_resource type="Script" path="res://scripts/world/world_generator.gd" id="2"]

[resource]
script = ExtResource("1")
id = &"harbor_demo"
display_name = "HARBOR DEMO"
description = "Explore the city waterfront."
world_script = ExtResource("2")
map_bounds = Rect2(-600, -600, 1200, 1200)
atlas_path = "res://assets/maps/port_aster.svg"
spawn_names = PackedStringArray("Central Heights")
activity_names = PackedStringArray("Free drive")
capture_filename = "harbor_demo.png"
```

For local island data use the optional resource templates in resources/maps.
Pin the JSON, atlas and water mask hashes, include the data paths and provide
a district lookup matching the package. See [Map system](MAP_SYSTEM.md).
