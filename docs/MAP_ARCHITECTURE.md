# Map architecture

## Definition and world interface

`resources/maps/*.tres` are `MapDefinition` resources. Each provides a stable
map ID, display name, world script, map bounds, optional atlas, and capture
filename. `scripts/core/main.gd` owns the current registry and creates the
selected script as a `MapWorld`.

`MapWorld` defines common conditions, time/weather cycling, safe spawn,
map bounds/atlas, start locations, district lookup, water lookup, and debug
reporting. Port Aster's `WorldGenerator` and Hatirjheel's
`HatirjheelWorldGenerator` implement map-specific geometry and scenery.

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
time/weather, and settings are stored by the existing `SaveManager`.

To add another map, implement the `MapWorld` contract, create a
`MapDefinition` resource, register it in `main.gd`, and provide its source
assets and attribution. Current world node names include compatibility names
for existing tests; unknown IDs use a generic map node name.

## Hatirjheel bridge surfaces

Bridge-tagged road ways are densified and assigned a smooth height profile.
The approach height is capped by way length and a nominal grade; longer
flyovers/expressways can reach a higher inferred deck. Rendered road vertices
and a row of oriented box collision shapes use the same elevated points. A
matching rail collider is placed along both edges where the mapped road is
wide enough. These values are gameplay approximations, not measured elevations
or a fully connected bridge/underpass graph.
