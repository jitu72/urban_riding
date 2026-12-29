# Map architecture

## Definition and world interface

`resources/maps/*.tres` are `MapDefinition` resources. Each provides a stable
map ID, display name, world script, bounds, atlas, description, environment
type, spawn names, activities, and capture filename. `scripts/core/main.gd`
registers two bundled maps and conditionally registers Tideway Keys and Liberty City
when their local data passes validation. Each selected script implements
`MapWorld`; only the selected environment is instantiated.

`MapWorld` defines common conditions, time/weather cycling, safe spawn,
map bounds/atlas, start locations, district lookup, water lookup, and debug
reporting. Port Aster's `WorldGenerator`, Hatirjheel's
`HatirjheelWorldGenerator`, and Tideway Keys' `TidewayKeysWorld` implement
map-specific geometry and scenery. `LibertyCityWorld` consumes only the
locally imported navigation database and creates one continuous collision
surface with batched visual roads and chunked building/tree collisions.

## Runtime switching

The main scene keeps one player vehicle, camera, HUD, and active map world.
Switching saves the active profile when leaving a drive, detaches and frees the
old world, then creates the selected map and restores its profile. The selector
preserves whether it was opened from the main menu or a paused drive. The
active map ID is stored in `user://urban_riding_map_selection.cfg`; CLI
`--map=<id>` overrides it for launch.

## Saves and extension

Port Aster continues using `user://urban_riding_profile.cfg` for compatibility.
Other maps use `user://profiles/<map-id>.cfg`. Vehicle transform, paint,
time/weather, selected start location, and settings are stored by the existing
`SaveManager`; invalid/out-of-bounds/water positions fall back to a safe map
start.

To add another map, implement the `MapWorld` contract, create a
`MapDefinition` resource, register it in `main.gd`, and provide its source
assets and attribution. Current world node names include compatibility names
for existing tests; unknown IDs use a generic map node name.

## Waterfront landmark

`MapDefinition` also exposes `has_ferris_wheel`, `wheel_position`, and
`wheel_yaw_degrees`. When enabled, `MapWorld.configure()` instantiates
`scenes/landmarks/FerrisWheel.tscn` at the configured transform. The wheel
reads `MapWorld.time_of_day` for automatic night LEDs and is freed with its
world on map switching. See `docs/FERRIS_WHEEL.md` for placement coordinates,
exports, and LOD/collision details.

Both supplied datasets stay local until redistribution
rights are verified. See `LIBERTY_CITY_IMPORT.md`; do not commit its JSON,
atlas, or water mask based only on the supplied package's presence.

## Hatirjheel bridge surfaces

Hatirjheel bridge-tagged road ways are densified and assigned a smooth height profile.
The approach height is capped by way length and a nominal grade; longer
flyovers/expressways can reach a higher inferred deck. Rendered road vertices
and a row of oriented box collision shapes use the same elevated points. A
matching rail collider is placed along both edges where the mapped road is
wide enough. These values are gameplay approximations, not measured elevations
or a fully connected bridge/underpass graph. Tideway Keys and Liberty City
crossings remain flat because their supplied data does not provide verified
elevations.
