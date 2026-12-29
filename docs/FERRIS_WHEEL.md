# Waterfront Ferris wheel

A reusable, fully procedural Ferris wheel landmark is available on all four
playable maps. No third-party 3D model is downloaded or bundled: the wheel is
generated at runtime by `scripts/landmarks/ferris_wheel.gd` and instantiated
from `scenes/landmarks/FerrisWheel.tscn`.

## Scene and configuration

`FerrisWheel.tscn` can be placed anywhere in a 3D scene. Its root script
exposes:

| Property | Default | Purpose |
| --- | ---: | --- |
| `radius` | `16.0` | Wheel radius in base metres; uniformly scales geometry and collision |
| `cabin_count` | `20` | Number of passenger gondolas (16–24) |
| `period_seconds` | `90.0` | Seconds per full revolution |
| `lights_enabled` | `true` | Master switch for night LEDs and glow |
| `led_energy` | `2.5` | Brightness of the animated LED shader and night glow lights |
| `night_starts_at` / `night_ends_at` | `18.5` / `6.0` | Clock hours during which LEDs illuminate |
| `detail_lod_distance` | `300.0` | Distance beyond which small lattice/railing detail is culled |
| `standalone_hour` | `12.0` | Clock hour used when no `MapWorld` parent supplies time of day |

Map placement is data-driven in `resources/maps/*.tres` via
`MapDefinition.has_ferris_wheel`, `wheel_position`, and `wheel_yaw_degrees`.
`MapWorld.configure()` instantiates the scene, sets its world position and yaw,
and adds it as a child of the active map world so it is freed on map switching
and pauses with gameplay.

## Geometry, motion and lighting

- **Structure:** twin circular rims, radial spokes, inner truss bracing, two
  A-frame support towers with footings and cross braces, a central hub, and a
  raised boarding deck with safety railings.
- **Cabins:** 20 colourful gondolas in six palette colours, open window frames,
  canopy, and suspension hanger. They are a single `MultiMesh` whose instance
  transforms are counter-rotated (`Basis(Vector3.BACK, -phase)`) against the
  rotor's `phase`, keeping every cabin level through a full revolution.
- **Animation:** `phase = fposmod(phase + TAU * delta / period_seconds, TAU)` in
  `_process(delta)`, giving one revolution every 90 seconds.
- **Night LEDs:** perimeter and spoke bulbs are one shadowless `MultiMesh` with
  an unshaded travelling-wave shader driven by `TIME` and `INSTANCE_ID`, plus
  two non-shadowing omni lights for a subtle warm hub and cool boarding-deck
  glow. Both visibility groups switch on automatically from `MapWorld.time_of_day`.
- **Shadows and collision:** all structural and cabin `MultiMeshInstance3D`
  geometry casts shadows; a single `StaticBody3D` (`FerrisWheelStructure`) holds
  oriented `BoxShape3D` shapes for the deck, legs, footings, and cross braces.
  The rotating wheel and gondolas have no physics bodies so they cannot snag
  vehicles.
- **Integrated-graphics optimizations:** one shared `StandardMaterial3D`
  (`vertex_color_use_as_albedo`), one shader material for LEDs, and seven
  `MultiMesh` batches. A two-level LOD culls fine truss and railing detail past
  `detail_lod_distance` while keeping the rim, spokes, hub, frame, cabins, and
  LEDs visible out to the camera's far plane. `cabins.custom_aabb` covers the
  full disc so cabin culling stays consistent while rotating.

## Placement

| Map | Position (X, Y, Z) | Yaw | Setting |
| --- | --- | ---: | --- |
| Port Aster | `(-210, -0.1, 427)` | `0°` | Old Harbor waterfront across the road from the harbour |
| Hatirjheel, Dhaka | `(-452, 0, -1788)` | `0°` | Open lakeside/recreational plot near Niketan |
| Tideway Keys | `(60, 0, -876)` | `0°` | North Channel beachfront beside the coast road |
| Liberty City | `(6651, 0, 1391)` | `-45°` | Little Bay waterfront open lot near Northern Gardens |

Each site was checked against the map's generated road, building, and water
collision/geometry so neither the boarding deck nor the 18.5 m cabin sweep
obstructs roads or buildings or extends into water. Liberty City's initial
dense industrial lot was moved to the open Little Bay waterfront after rendered
review showed surrounding towers hid the wheel from the road.

## Verification

`tests/ferris_wheel_test.gd` runs headless or with real rendering and checks:
90-second period, half/full turn, upright cabins on every step, 16–24 cabins,
footprint and cabin-sweep clearance, boarding-deck collision, water corners,
night lighting across six clock hours, LOD distances, MultiMesh batching,
custom exported properties, and visible/hidden frame cost. It preserves and
restores the user's saved profile, map selection, and settings.

Graphical captures (12:00 and 22:00) are written to and committed under
`artifacts/screenshots/ferris_wheel/` as visual evidence for all four maps.
