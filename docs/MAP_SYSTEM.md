# Map system

The root project runs one main scene. MapDefinition resources in `resources/maps`
describe the available worlds. Main registers the validated resources in
`MAP_DEFINITIONS` order. It retains atlas previews and start metadata, while
only the current world builds geometry. Optional packages must match the three
SHA-256 values recorded in their definition. Missing local packages are skipped.

| ID | Origin X,Z | Width × depth in metres | Starts | Activity |
|---|---|---|---|---|
| port_aster | −600, −600 | 1200 × 1200 | 1 | Free drive |
| hatirjheel_dhaka | −2880, −2140 | 5200 × 3400 | 7 | Free drive with traffic |
| tideway_keys | −1600, −1000 | 3200 × 2000 | 7 | Free drive and Runway 36 |
| liberty_city | 3000, 800 | 4800 × 3600 | 7 | Free drive |

## Local installation

Keep standalone projects out of exports. Place each extracted package with
its own `map` folder directly below the repository root. Put a blank
`.gdignore` in each package root. Run these commands from the root.

```sh
godot --headless --editor --quit
godot --headless --script tools/import_local_maps.gd
godot --headless --editor --quit
godot --path .
```

The importer looks for tideway.json and liberty.json and checks atlas.png
and lake.png alongside each. It refuses to overwrite modified data. It
copies no scripts, project settings, or resource identifiers. Keep
`assets/maps/tideway_keys/`, `maps/liberty_city/`, the source packages and
local screenshots out of distributed builds. Git ignores alone do not
configure the Godot exporter. Export from a clean checkout without local
packages and include the Hatirjheel JSON in non-resource export filters.

## Runtime

Main exposes register_map, get_available_maps, get_current_map and reload_map.
The selector passes a map ID, start index and optional conditions into
_switch_map. MapWorld provides get_start_locations, get_map_bounds,
prepare_spawn, in_water and safe transform lookup. New worlds are configured
off-tree before disposing of the previous world. A failed validation leaves
the previous world available. Stage signals cover loading start, progress,
unload, active-map change, success and failure. The progress bar counts
completed phases. Road mesh generation still runs synchronously on the main
thread. The vehicle stays frozen through placement and physics synchronization.

Port Aster uses the legacy profile. Other maps use `user://profiles/<id>.cfg`.
Time, weather, paint, last district, start name and transform travel with the
profile. Display and input preferences use urban_riding_settings.cfg. Continue
restores a validated position. A new drive uses the selected start. On the
two island maps, invalid positions and building interiors fall back to the
first stop. Off-centre restores may snap to the nearest safe road.
The Tideway stopwatch runs on physics ticks between the two runway markings.
Leaving the strip cancels the run. Its best time lives in the Tideway profile.

## Geometry and navigation

Island data stores metres in X,Z. Liberty's negative source Y conversion
has already been applied. Road width is field 2 and field 6 alternates X,Z.
Building height is field 1 and field 3 holds a footprint. Stops contain name,
X, Z and yaw in radians. Tideway places are a name-to-point dictionary.
Liberty places are rectangles with name, minimum X/Z and maximum X/Z.
Hatirjheel uses separate bridge and road logic. Its raw bounds end in
maximum coordinates, while the resource uses width and depth.

The island generator batches road visuals by 200 m cell over one collision
plane. Nearby cells build facade meshes, two-sided wall collisions and
cylinders for trunks and lamps. A 3.2-cell load radius and 3.7-cell unload
radius reduce churn. Tideway adds solid rail sections inside its channels.
Liberty intersections share ground level. No elevation is inferred there.

The atlas, spawn markers and mask use (XZ − bounds origin) / bounds size.
White mask pixels trigger recovery. Full maps use aspect fit. The driving
map compensates for the clamped crop at edges. Use minus and equals to zoom,
M for the full map, Tab for selection and number keys to visit starts.
