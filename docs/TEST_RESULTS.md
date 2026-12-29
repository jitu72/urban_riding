# Test Results

## Automated checks

### Waterfront Ferris wheel (2026-12-29)

```text
godot --headless --path . --script res://tests/ferris_wheel_test.gd
PASS: 90 s revolution, half/full turn, upright cabins, 20 gondolas,
      footprint/sweep clearance, deck collision, water corners,
      night LEDs at 19/22/5 and off at 12/17/7, LOD distances,
      MultiMesh batching, custom exports on all four maps

godot --path . --script res://tests/ferris_wheel_test.gd
PASS: actual MultiMesh instance counter-rotation and rendered day/night
      captures on all four maps; 8 screenshots written to
      artifacts/screenshots/ferris_wheel/
      1600x900: +13 draw calls with wheel visible; 16.62-16.92 ms/frame
      (AMD Radeon integrated GPU, Mesa 26.3.2 GL Compatibility)
```

The rendered check moves the vehicle to a nearby road viewpoint with a clear
line of sight to the wheel. Liberty City's original dense industrial site was
rejected during visual review and relocated to the Little Bay waterfront.
`bash tests/run_regression_suite.sh` passed all eight core scripts afterwards,
including map switching and vehicle physics.

### Core regression baseline

Latest completed core-suite run on 2026-12-29:

```text
bash tests/run_regression_suite.sh
PASS: overhaul_state_regression_test.gd
PASS: multimap_integration_test.gd
PASS: save_recovery_test.gd
PASS: vehicle_regression_test.gd
PASS: road_ramp_stability_test.gd
PASS: driving_smoke_test.gd (358 road segments; 9.7 m/s peak)
PASS: world_vegetation_test.gd
PASS: tree_collision_test.gd
```

Earlier completed run on 2026-12-28:

```text
godot --headless --path . --script res://tests/driving_smoke_test.gd
PASS: main scene, six landmarks, road network, acceleration, braking, reverse, recovery
INFO: 358 road segments; vehicle acceleration reached 9.7 m/s

godot --headless --path . --script res://tests/world_vegetation_test.gd
PASS: seeds 4078, 41, 8137, and 99173; 488 trees total; zero invalid placements
PASS: deterministic repeated seed and tree-collision chunk disable/restore

godot --headless --path . --script res://tests/tree_collision_test.gd
PASS: 10/30/60/100 km/h impacts; remaining trunk distance 3.22/2.23/2.22/2.20 m

godot --headless --path . --script res://tests/vehicle_regression_test.gd
PASS: 30-second stationary settling; final height range 0.000 m, peak vertical speed 0.000 m/s
PASS: reverse, braking before direction changes, reverse uphill, HUD/lights/camera/speed limit, and reset
PASS: controlled bump and acceleration/braking/cornering; peak height 0.82 m, peak vertical speed 0.38 m/s

godot --path . --script res://tests/road_ramp_stability_test.gd
PASS: 60 km/h Port Aster Link trace; 0.0248 m road-relative height-error range,
      0.2167 rad/s peak angular speed, and 4/4 minimum grounded wheels

godot --path . --script res://tests/vehicle_cockpit_capture.gd
PASS: translucent windshield, driver-eye anchor, steering wheel and live
      instruments, cockpit reverse camera; four rendered 1600x900 captures
```

The smoke test also toggles F7 physics visualization and verifies that road,
tree, and vehicle debug geometry is exposed. Vegetation checks independently
measure clearance to every generated road segment for the listed seeds.
Transmission tests verify signed speed relative to vehicle forward, braking
before switching direction, the R HUD/lights/camera state, reverse speed
limiting, reset, and reverse progress uphill on Port Aster Link.

The full rendered diagnostic profile remained settled on flat roads through
acceleration, braking, reverse, and isolated gentle left/right turns. Actual
speed peaks were 19.4 km/h for the 20 target, 58.0 km/h for the 60 target, and
102.4 km/h during a 14-second 120 km/h target phase; the 120 target was not
reached in that interval.

## Root causes and fixes

| Bug | Root cause | Implemented fix and regression |
| --- | --- | --- |
| Trees on roads | Placement checked the unjittered grid candidate instead of the final planted position and did not use the generated road-segment geometry. | `scripts/world/world_generator.gd` now indexes actual road segments spatially and validates final 3D positions against road widths, clearance margins, roundabouts, buildings, props, parked vehicles, and spawn areas. `world_vegetation_test.gd` verifies four seeds, deterministic regeneration, and zero violations. |
| No reverse | Reverse input only acted as service braking; there was no reverse gear or signed-drive state. | `scripts/vehicle/vehicle_controller.gd` now has explicit forward/reverse and brake-before-shift states with signed longitudinal speed and a reverse cap. `vehicle_visuals.gd` and `hud.gd` expose reverse lamps and R; `vehicle_regression_test.gd` covers direction changes, uphill reverse, lamps, HUD, camera, speed, and reset. |
| Bouncing | The original preload issue had been corrected, but the damper still passed a body-local contact offset to Godot's `get_velocity_at_local_position()`, whose documented argument is an offset in global coordinates. On rotated/sloped roads this made damping velocities and wheel loads incorrect, causing contact loss and oscillation. | The damper now passes the global `contact_offset` directly. Pitched-road collision boxes also use full 3D segment length. A 60 km/h ramp regression checks road-relative height, angular velocity, and all four wheel contacts; the 30-second flat settle, bump, braking, and cornering checks remain. |
| Vehicles pass through trees | Tree trunks were rendered through MultiMesh instances without any corresponding physics bodies. | Each rendered trunk now has a scaled cylinder in a static collision chunk. `tree_collision_test.gd` checks 10-100 km/h impacts; vegetation tests verify collider counts and chunk disable/restore. |

Core files changed: `scripts/world/world_generator.gd`,
`scripts/vehicle/vehicle_controller.gd`, `scripts/vehicle/vehicle_visuals.gd`,
`scripts/vehicle/vehicle_camera.gd`, `scripts/core/main.gd`,
`scripts/ui/hud.gd`, and `project.godot`. Regression coverage is in
`tests/driving_smoke_test.gd`,
`tests/world_vegetation_test.gd`, `tests/tree_collision_test.gd`,
`tests/vehicle_regression_test.gd`, `tests/road_ramp_stability_test.gd`,
`tests/vehicle_cockpit_capture.gd`, and
`tests/capture_bugfix_screenshots.gd`. Project status, development history,
changelog, performance measurements, and this results file record the fixes.

The collision test checks the generated scaled trunk at four impact speeds.
Chunk reload coverage toggles the grouped trunk shapes on and off; it is not a
test of a streaming implementation, because real world streaming is not
implemented. Suspension checks include a 30-second stationary settle, a
controlled bump with acceleration/braking/cornering, and the elevated Port
Aster Link at 60 km/h. The ramp regression's before/after traces show:

| Metric | Before | After |
| --- | ---: | ---: |
| Road-relative height-error range | 0.3398 m | 0.0248 m |
| Peak angular speed | 2.006 rad/s | 0.217 rad/s |
| Minimum grounded wheel rays | 1 | 4 |

Road-seam continuity across every segment, every prop collision type, multiple
vehicle models, settings/save failures, and export targets remain unverified.

The cockpit uses alpha-blended cabin glass and a driver-eye marker. The
dashboard instruments display live speed, gear, and RPM; mouse look works in
cockpit mode, and reverse automatically faces behind the vehicle. Rendered
captures are `artifacts/screenshots/vehicle_overhaul/01_cockpit_stationary.png`,
`02_external_driving.png`, `03_cockpit_driving.png`, and
`04_cockpit_reverse.png`. They were inspected at 1600x900 on the local GL
Compatibility renderer.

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
- `artifacts/screenshots/vehicle_overhaul/01_cockpit_stationary.png`,
  `02_external_driving.png`, and `03_cockpit_driving.png`: translucent cockpit
  and rendered driving views inspected after the camera/interior changes.

The latest warmed-up downtown capture after the cockpit and physics changes
reported:

| Measure | Result |
| --- | ---: |
| Average frame rate | 58.5 FPS |
| 95th-percentile frame time | 16.67 ms |
| Draw calls | 296 |
| Physics processing | 1.24 ms |

The frame sample contains the most recent 180 frames after a 600-frame scene
warm-up. Against the immediately previous sample (58.7 FPS, 284 draw calls,
1.15 ms physics), the latest run used 12 more draw calls and 0.09 ms more
physics time; average frame rate remained within the 60 Hz refresh limit.
These are single-run observations, not repeated benchmarks or guarantees for
other GPUs or districts. The inspected images still show a sparse low-poly
streetscape; they verify the gameplay fixes, not final art quality.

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

## Overhaul branch follow-up

The following checks passed on `feature/urban-riding-overhaul` after the core
state/save/telemetry/camera fixes:

```text
overhaul_state_regression_test.gd
PASS saved yaw restoration on a valid nearest-road spawn
PASS live F3 debug updates with current district/world/vehicle values
PASS immediate telemetry gear update and simulation-delta cadence
PASS camera recenter delay and cockpit yaw bounds
PASS reset from pause resumes physics, HUD, input, and recovery
PASS map open/close restores both driving and paused states
PASS settings persist immediately and zero volume mutes the master bus

save_recovery_test.gd
PASS primary-save corruption recovers from backup
PASS schema migration, defaults, and invalid-data rejection

vehicle_regression_test.gd
PASS 30-second stationary settling; 0.000 m final height range,
     0.000 m/s peak vertical speed
PASS reverse, direction-change braking, uphill reverse, lamps/HUD/camera,
     speed limit, and reset
PASS controlled bump and acceleration/braking/cornering;
     0.82 m peak height and 0.46 m/s peak vertical speed

road_ramp_stability_test.gd
PASS controlled track: 0.0206 m height range, 0.0764 rad/s peak angular speed,
     4/4 minimum grounded wheels
PASS controlled bump: 0.316 m/s peak vertical speed
PASS current generated Port Aster Link route: 4/4 minimum grounded wheels

driving_smoke_test.gd
PASS scene, six landmarks, 358 road segments, acceleration, braking,
     reverse, and recovery

world_vegetation_test.gd
PASS seeds 4078/41/8137/99173: 566/548/531/554 clear trees,
     deterministic placement and chunk collision reload

tree_collision_test.gd
PASS trunk collision at 10/30/60/100 km/h
```

All seven checks above also passed consecutively through
`tests/run_regression_suite.sh`, which stops and returns nonzero on the first
failed test. Earlier sections contain historical results from the
default-branch implementation and should not be read as measurements from this
branch's latest run.

## Post-fix graphical capture

Launched the actual game with Godot 4.7.2's GL Compatibility renderer on the
local AMD Radeon integrated GPU. The inspected 3072x1728 capture is
`artifacts/screenshots/urban_riding_downtown_day.png`; it shows deterministic
noon/clear conditions, Central Heights, a marked urban road, player vehicle,
and HUD. The city still has simple procedural forms and sparse street-level
detail; this is functional gameplay evidence, not completion of the art goal.

| Measure | Result |
| --- | ---: |
| Average frame rate | 60.0 FPS |
| 95th-percentile frame time | 16.67 ms |
| Draw calls | 419 |
| Physics processing | 1.94 ms |

This is one display-limited capture, not a repeated or hardware-wide
performance result. Compared with the old dark 22:54 baseline screenshot,
capture mode now presents a deterministic noon/clear view.

## Four maps • 2026-12-29

Godot 4.7.2 Fedora, GL Compatibility. Test profiles used temporary XDG data
directories. Headless editor validation succeeded outside the sandbox.
The editor ignored the nested Hatirjheel project. The restricted sandbox had
blocked the editor's TCP listener during an earlier scan.

All 11 headless tests returned zero with no script errors. These covered
driving smoke, expanded maps, map collisions, map loading, multimap
integration, overhaul state, road/ramp stability, save recovery, trees,
vehicle regression and vegetation. The missing-map and corrupt-profile
warnings were deliberate. The route test found no water at 21,956 Tideway
and 128,355 Liberty road samples. An independent spatial audit found no
tree, lamp or building intersections with centre lines buffered by half the
supplied road width plus 0.25 m.

The GPU runs included capture_bugfix_screenshots, vehicle_cockpit_capture,
vehicle_physics_diagnostics and map_collision_test, all with exit code zero.
The legacy capture scripts ran in a temporary project copy to preserve earlier
evidence. A desktop run observed 1,800 settled physics ticks on each map with
peak absolute vertical speeds below 0.00003 m/s, ran the shared controls
and captured the four camera modes across the drive. It was interrupted
during subsequent cycling. Earlier concurrent runs reported X11 pointer
contention. An intermittent engine self-list diagnostic during switching
did not recur in the final five-cycle run after deferred disposal.

The final rendered cycles and separate restart both returned zero. Fullscreen
was toggled, and the window reported 1280×720, 1366×768, 1600×900 and
1920×1080. The restored Liberty position was (5138.75, 0.723383, 3848.75).
QA rechecked the corrected Hatirjheel deck with the cockpit and chase cameras.

Run from the repo root with both packages installed. These tests can write
profiles, so use disposable data directories. The restart uses the same
directory as the preceding graphical test.

```sh
for test in tests/*test.gd; do
  XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --script "$test" || exit 1
done
export XDG_DATA_HOME="$(mktemp -d)"
godot --path . --script tests/rendered_maps.gd -- --map=port_aster --cycles --no-mouse-grab
godot --path . --script tests/rendered_maps.gd -- --restore --no-mouse-grab
XDG_DATA_HOME="$(mktemp -d)" godot --path . --fixed-fps 60 --script tests/map_collision_test.gd -- --no-mouse-grab
XDG_DATA_HOME="$(mktemp -d)" godot --path . --script tests/map_endurance.gd -- --no-mouse-grab
```

Omit `--cycles` to exercise the full stationary, camera and driving phases.
