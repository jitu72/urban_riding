# Test Results

## Automated checks

Latest completed run on 2026-12-28:

```text
godot --headless --path . --script res://tests/driving_smoke_test.gd
PASS: main scene, six landmarks, road network, acceleration, braking, reverse, recovery
INFO: 41 road segments; vehicle acceleration reached 9.8 m/s

godot --headless --path . --script res://tests/world_vegetation_test.gd
PASS: seeds 4078, 41, 8137, and 99173; 488 trees total; zero invalid placements
PASS: deterministic repeated seed and tree-collision chunk disable/restore

godot --headless --path . --script res://tests/tree_collision_test.gd
PASS: 10/30/60/100 km/h impacts; remaining trunk distance 3.22/2.23/2.22/2.20 m

godot --headless --path . --script res://tests/vehicle_regression_test.gd
PASS: 30-second stationary settling; final height range 0.000 m, peak vertical speed 0.000 m/s
PASS: reverse, braking before direction changes, reverse uphill, HUD/lights/camera/speed limit, and reset
PASS: controlled bump and acceleration/braking/cornering; peak height 0.82 m, peak vertical speed 0.38 m/s
```

The smoke test also toggles F7 physics visualization and verifies that road,
tree, and vehicle debug geometry is exposed. Vegetation checks independently
measure clearance to every generated road segment for the listed seeds.
Transmission tests verify signed speed relative to vehicle forward, braking
before switching direction, the R HUD/lights/camera state, reverse speed
limiting, reset, and reverse progress uphill on Port Aster Link.

## Root causes and fixes

| Bug | Root cause | Implemented fix and regression |
| --- | --- | --- |
| Trees on roads | Placement checked the unjittered grid candidate instead of the final planted position and did not use the generated road-segment geometry. | `scripts/world/world_generator.gd` now indexes actual road segments spatially and validates final 3D positions against road widths, clearance margins, roundabouts, buildings, props, parked vehicles, and spawn areas. `world_vegetation_test.gd` verifies four seeds, deterministic regeneration, and zero violations. |
| No reverse | Reverse input only acted as service braking; there was no reverse gear or signed-drive state. | `scripts/vehicle/vehicle_controller.gd` now has explicit forward/reverse and brake-before-shift states with signed longitudinal speed and a reverse cap. `vehicle_visuals.gd` and `hud.gd` expose reverse lamps and R; `vehicle_regression_test.gd` covers direction changes, uphill reverse, lamps, HUD, camera, speed, and reset. |
| Bouncing | The custom raycast suspension added a static quarter-weight preload on top of compression spring force, with fixed weak damping that did not match sprung mass. | Suspension stiffness and damping are derived from sprung mass, 1.8 Hz natural frequency, and a 0.82 damping ratio; force/travel and anti-roll are bounded. The vehicle regression covers a 30-second settle, controlled bump, acceleration, braking, and cornering. |
| Vehicles pass through trees | Tree trunks were rendered through MultiMesh instances without any corresponding physics bodies. | Each rendered trunk now has a scaled cylinder in a static collision chunk. `tree_collision_test.gd` checks 10-100 km/h impacts; vegetation tests verify collider counts and chunk disable/restore. |

Core files changed: `scripts/world/world_generator.gd`,
`scripts/vehicle/vehicle_controller.gd`, `scripts/vehicle/vehicle_visuals.gd`,
`scripts/core/main.gd`, `scripts/ui/hud.gd`, and `project.godot`. Regression
coverage is in `tests/driving_smoke_test.gd`,
`tests/world_vegetation_test.gd`, `tests/tree_collision_test.gd`,
`tests/vehicle_regression_test.gd`, and
`tests/capture_bugfix_screenshots.gd`. Project status, development history,
changelog, performance measurements, and this results file record the fixes.

The collision test checks the generated scaled trunk at four impact speeds.
Chunk reload coverage toggles the grouped trunk shapes on and off; it is not a
test of a streaming implementation, because real world streaming is not
implemented. Suspension checks include a 30-second stationary settle and one
controlled bump with acceleration, braking, and cornering. Road-seam continuity
across every segment, every prop collision type, multiple vehicle models,
settings/save failures, and export targets remain unverified.

## Graphical run

The project was launched on an AMD Radeon integrated GPU using Godot 4.7.2,
Mesa 26.3.2, and the GL Compatibility renderer. Fresh 1600x900 gameplay
screenshots were captured and inspected:

- `artifacts/screenshots/urban_riding_downtown_day.png`: Central Heights road,
  vehicle, UI, and clear driving surface; roadside trees remain in the scene.
- `artifacts/screenshots/urban_riding_reverse.png`: vehicle moving backward
  with R displayed on the HUD.
- `artifacts/screenshots/urban_riding_settled.png`: stopped vehicle on the
  level road.
- `artifacts/screenshots/urban_riding_tree_impact.png`: vehicle deflected by
  the visible tree trunk, with 2.22 m remaining trunk clearance.

One warmed-up downtown capture reported:

| Measure | Result |
| --- | ---: |
| Average frame rate | 58.7 FPS |
| 95th-percentile frame time | 16.67 ms |
| Draw calls | 284 |
| Physics processing | 1.15 ms |

The frame sample contains the most recent 180 frames after a 600-frame scene
warm-up. Against the previous single local sample (59.7 FPS, 290 draw calls,
1.16 ms physics), this run shows no measurable physics-cost increase; the
average frame-rate difference is within the 60 Hz refresh limit. These are
single-run observations, not repeated benchmarks or guarantees for other GPUs
or districts. The inspected images still show a sparse low-poly streetscape;
they verify the gameplay fixes, not final art quality.

## Current capture command

```sh
godot --path . -- --start-driving --drive-test --capture
```

The resulting screenshot is stored at
`artifacts/screenshots/urban_riding_downtown_day.png`; capture mode now places
the vehicle at a known downtown spawn regardless of the saved profile.

Bug-fix state captures can be reproduced on a graphical display with:

```sh
godot --path . --script res://tests/capture_bugfix_screenshots.gd
```
