# urban_riding Development Log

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
