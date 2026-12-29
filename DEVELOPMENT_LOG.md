# urban_riding Development Log

## 2026-12-29 — Animated waterfront Ferris wheel

- Built `scenes/landmarks/ferris_wheel.gd` and `FerrisWheel.tscn` as a reusable
  procedural landmark with configurable radius, cabin count, period, lighting,
  and LOD distance; added `has_ferris_wheel`, `wheel_position`, and
  `wheel_yaw_degrees` exports to `MapDefinition` and instantiation in
  `MapWorld.configure()`.
- Implemented twin rims, spokes, lattice bracing, A-frame towers and hub,
  boarding deck with railings, 20 colourful cabins, structural `BoxShape3D`
  collisions on one `StaticBody3D`, cast shadows, 90-second delta rotation,
  cabin counter-rotation, two-tier distance LOD, and an animated LED shader
  plus night glow lights tied to `MapWorld.time_of_day`.
- Placed and visually reviewed the wheel on all four maps. Liberty City's first
  site between dense industrial towers was replaced with an open Little Bay
  waterfront plot after rendered inspection.
- Added `tests/ferris_wheel_test.gd` and ran it headless and graphically on the
  AMD Radeon integrated GPU (Godot 4.7.2, Mesa GL Compatibility). Verified
  rotation, upright cabins, footprint/sweep clearance, deck collision, night
  LEDs, LOD, custom properties, day/night screenshots, and frame cost (~13
  extra draw calls; ~16.7 ms/frame at 1600x900). The eight-script core
  regression suite passed afterwards.

## 2026-12-28 — Shared maps and Hatirjheel integration milestone

- Added `MapWorld`, data-driven `MapDefinition` resources, runtime map
  selection/switching, map-aware HUD/minimap, and independent map profile paths.
  Port Aster continues using its original save path.
- Integrated the OSM-derived Hatirjheel roads, building outlines, water,
  greenery, map atlas, and shoreline mask. Added the ODbL notice and visible
  in-game attribution.
- Added sampled, eased elevations and matching deck/rail collision to
  bridge-tagged roads. Heights are gameplay estimates, not surveyed elevations.
- Added a procedural Dhaka tea stall, Bangla signs, parked CNG/rickshaw/bus
  examples, pedestrian figures, an amphitheatre fountain, and a simple
  water-mask-bounded water-taxi shuttle. Added moving CNG, cycle-rickshaw, and
  bus actors on selected mapped routes with left-hand lane offsets; they do
  not yet handle intersections, collision, signals, or avoidance.
- Added `tests/multimap_integration_test.gd` for independent profiles,
  switching, both-map driving, paused switching, and bridge collision.
- Verified Godot 4.7.2 headless import/parse and the integration test. The
  player moved 5.2 m in Port Aster and 6.2 m in Hatirjheel; four repeated map
  switches passed; a 3.81 m Modhubag deck was hit by the matching collider.
- Captured and inspected rendered 3072x1728 Port Aster and 1600x900 Hatirjheel
  gameplay frames on the AMD Radeon integrated GPU. The Hatirjheel frame shows
  the map and OSM credit but the streetscape remains sparse and low-detail.
- Still open: Bangla glyph verification, night/monsoon screenshots, complete
  bridge/road continuity, traffic interactions/signals, route navigation,
  audio, and Hatirjheel GPU profiling.

## 2026-12-28 — Overhaul core-state and physics-test milestone

- Replaced ramp checks tied to obsolete world coordinates with a deterministic
  physics track and a current named-route probe. The controlled 60 km/h run
  held road-relative height range to 0.0206 m, peak angular speed to
  0.0764 rad/s, and retained 4/4 wheel contacts; the bump peaked at 0.316 m/s.
- Fixed live F3 refresh; pause reset; full-map pause/restore from gameplay and
  pause; saved-yaw restoration with nearest-road recovery; save schema/type
  validation and backup recovery; honest save status; simulation-time
  telemetry and immediate gear updates; camera recentering and cockpit limits;
  and settings persistence with a true zero-volume master mute.
- Added focused state and save-recovery tests. The state test now verifies
  gear-change telemetry is immediate and subsequent emissions use simulation
  delta.
- Added `tests/run_regression_suite.sh` to execute seven core regression
  scripts in sequence and fail immediately on a test error; the aggregate run
  passed.
- Re-ran state, save-recovery, vehicle, controlled-road, smoke, vegetation,
  and tree-collision checks; all passed. Exact results are in
  `docs/TEST_RESULTS.md`.
- Launched graphical gameplay after the fixes and inspected
  `artifacts/screenshots/urban_riding_downtown_day.png`. Capture mode now
  yields a deterministic noon/clear downtown view. The single 3072x1728
  display-limited sample measured 60.0 FPS average, 16.67 ms p95, 419 draw
  calls, and 1.94 ms physics.
- Corrected baseline world counts: 358 individual road segments in 41 route
  arrays, 347 buildings, and 566 trees for default seed 4078.
- Remaining: comprehensive settings verification, failure-case save/spawn
  matrix, expanded handling tests, assets/visual
  improvement, traffic, audio, GPS, activities, and release/export validation.

## 2026-12-28 — Suspension damping and cockpit overhaul

- Traced the remaining ramp bounce to a coordinate-space mismatch: the
  suspension damper converted its contact offset to body-local coordinates
  before calling Godot's `get_velocity_at_local_position()`, whose documented
  argument is a global-space offset from the body origin. Passing the global
  contact offset directly corrected damper direction and wheel-load balance.
- Re-ran the same 60 km/h Port Aster Link trace. Road-relative height-error
  range fell from 0.3398 m to 0.0248 m, peak angular speed from 2.006 to
  0.217 rad/s, and all four wheel rays remained grounded. The stationary
  ramp-settle trace fell from 0.3332 m to 0.0052 m height-error range.
- Corrected pitched-road collision length to use the segment's full 3D length,
  matching the visual road surface instead of shortening the box when rotated.
- Made the windshield and cabin glass translucent, added a driver-eye anchor,
  steering wheel/column and live speed/RPM/gear displays, moved the cockpit
  camera to the eye marker, enabled cockpit mouse-look and reverse-facing view,
  separated chase-camera distances, and used interpolated vehicle transforms
  for camera follow.
- Captured and inspected rendered 1600x900 stationary-cockpit, driving,
  exterior-driving, and reversing-cockpit images in
  `artifacts/screenshots/vehicle_overhaul/`.
- Validation passed: 30-second vehicle settle, reverse/HUD/lights/camera and
  uphill reverse, bump/cornering, four-seed vegetation, 10-100 km/h tree
  impacts, ramp stability, cockpit transparency/instrument checks, scene
  parsing, and driving smoke tests.
- Latest single warmed-up integrated-GPU sample: 58.5 FPS average, 16.67 ms
  p95, 296 draw calls, 1.24 ms physics. The earlier sample was 58.7 FPS,
  16.67 ms p95, 284 draw calls, and 1.15 ms physics; repeat runs and more
  districts are needed to separate noise from the added cockpit geometry.
- Remaining: validate the entire road network and additional vehicles, and
  continue improving the low-poly city and cockpit detail.

## 2026-12-28 — Critical driving and environment fixes

- Corrected vegetation placement to test the final seeded positions against a
  spatial index of generated road segments plus intersection, building, prop,
  parked-vehicle, and spawn exclusions. Four tested seeds retained 488 trees
  total with zero reported placement violations.
- Added scaled trunk cylinders grouped in static collision chunks, and static
  collision for selected substantial props. Tree impacts stop or deflect the
  test vehicle at 10, 30, 60, and 100 km/h; chunk disable/restore is covered.
- Reworked the transmission as explicit forward, reverse, and brake-before-shift
  states. Regression coverage verifies direction changes, uphill reverse, R
  HUD/lights/camera, the reverse speed cap, conflicting input handling, and
  reset behavior.
- Replaced the suspension's excess spring preload and weak fixed damping with
  per-vehicle sprung-mass tuning (1.8 Hz natural frequency, 0.82 damping ratio),
  clamped travel forces, and limited anti-roll. A 30-second stationary test
  reports a 0.000 m final height range and 0.000 m/s peak vertical speed; a
  controlled bump test peaks at 0.38 m/s vertical speed.
- Added the F7 physics visualization and expanded F3 telemetry. Headless smoke
  coverage initializes and toggles road/tree and vehicle debug geometry.
- Captured and inspected fresh 1600x900 rendered frames for normal driving,
  reverse, a settled vehicle, and a tree impact. The warmed-up local sample
  reported 58.7 FPS average, 16.67 ms p95, 284 draw calls, and 1.15 ms physics
  time; the previous local sample measured 59.7 FPS, 290 draw calls, and
  1.16 ms physics time.
- Validation completed: smoke, four-seed vegetation, four-speed tree impact,
  reverse/suspension regressions, graphical capture, and screenshot inspection.
  Full real-world streaming, additional driveable vehicles, broad seam tests,
  and impacts against every prop class remain unverified.

## 2026-12-28 — Playable driving foundation and performance capture

- Added a procedural Port Aster scene, custom ASTER C100 vehicle, driving
  controller, camera modes, HUD/minimap, basic settings and profile persistence.
- Fixed the missing vehicle collider and spawn height found during graphical
  launch; replaced road drawing after the first capture showed invisible roads.
- Added a smoke test for road/landmark generation and core vehicle controls.
- Extended graphical capture warm-up to 600 frames and disabled shadow casting
  on instanced road markings and small decorative props.
- Made capture mode use a deterministic Central Heights spawn so screenshots
  are not affected by the player's saved position.
- Shortened the default chase-camera distance to better show the vehicle.
- Tested denser downtown building placement, then reverted it after a side-road
  capture showed a severe frame-time regression. The current building layout
  keeps its previous spacing; the measured regression is documented as an
  unsuccessful experiment, not the current build's performance result.
- Captured and inspected the deterministic 1600x900 gameplay image. The view
  shows the road through the Central Heights landmark towers; surrounding
  streets still need more building and street-level detail.
- Latest completed graphical sample: 59.7 FPS average, 16.67 ms p95 frame time,
  290 draw calls, 1.16 ms physics. Environment: Godot 4.7.2, Mesa 26.3.2 GL
  Compatibility, AMD Radeon integrated graphics. One warmed-up sample.
- Validation completed: Godot headless editor parse and
  `tests/driving_smoke_test.gd` both passed.

## Remaining work

Increase city/environment density and art quality, improve vehicle feel/model
detail, and continue visual inspection at representative locations. Implement
dynamic traffic, audio, navigation, richer gameplay and settings/save handling;
expand automated tests, measure performance across representative scenes, and
verify release/export setup. See `PROJECT_CONTEXT.md` for current scope and
known gaps.

## 2026-12-29 • Map integration

Extended the in-progress registry, consolidated island geometry, isolated
local assets and added selection, spawn previews and recovery checks.
Graphical QA exposed a bridge deck over the Hatirjheel start and an ignored
window resize. Both were corrected and recaptured. Repeated switching and
a separate process restart passed. See docs/MAP_INTEGRATION_REPORT.md.
