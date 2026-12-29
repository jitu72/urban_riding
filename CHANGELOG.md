# Changelog

## Unreleased • Waterfront Ferris wheel

- Added a reusable procedural `scenes/landmarks/FerrisWheel.tscn` with
  configurable radius, cabin count, revolution period, night LEDs and LOD
  distance; driven by shared materials, MultiMesh batches and delta animation.
- Added 90-second rotation, counter-rotated upright cabins (20 by default),
  structural collisions, cast shadows, two-tier distance LOD, and automatic
  colourful LED illumination at night.
- Placed the landmark on Port Aster, Hatirjheel Dhaka, Tideway Keys and
  Liberty City waterfront/recreational sites without obstructing roads or
  buildings; moved Liberty City from a dense industrial lot to Little Bay.
- Added `tests/ferris_wheel_test.gd` covering rotation, cabin orientation,
  placement, collisions, lighting, LOD, custom exports, rendered day/night
  screenshots and frame cost; documented in `docs/FERRIS_WHEEL.md`.

## Unreleased • Four-map integration

- Added verified local imports for Tideway Keys and Liberty City and shared streamed scenery.
- Added start previews, weather and time selection, graphics presets and per-map saves.
- Fixed Hatirjheel bridge placement, edge minimap positioning and window resizing.
- Added headless and GPU regression scripts, including the runway sprint.

## 0.1.3 — Overhaul state and test foundations

- Added controlled physics-test geometry and a generated-route stability probe,
  replacing obsolete ramp coordinates without weakening test thresholds.
- Fixed debug refresh, pause-reset and map-state restoration, saved vehicle
  orientation recovery, save validation/backup recovery, simulation-time
  telemetry, and camera recentering.
- Persisted settings on change and made zero master volume produce silence.
- Added focused state/save regressions, a seven-script aggregate test runner,
  and updated graphical gameplay evidence.

## 0.1.2 — Suspension and cockpit refinement

- Fixed suspension damping velocity sampling on rotated/slope surfaces,
  eliminating the reproduced ramp-induced wheel-contact loss and oscillation.
- Matched pitched-road collision length to the complete 3D road segment.
- Added translucent cabin glass, a driver-eye anchor, steering controls and
  live cockpit speed/RPM/gear displays.
- Improved cockpit look input, reverse-facing view, chase-camera separation,
  and interpolated camera following.
- Added ramp-stability and rendered cockpit/gameplay regression captures.

## 0.1.1 — Critical gameplay fixes

- Prevented generated vegetation from intersecting road corridors and key
  reserved areas using final-position checks against indexed road geometry.
- Added chunk-grouped static trunk collision and collision for selected solid
  roadside props.
- Added an automatic forward/reverse transmission with brake-before-shift,
  reverse speed limiting, reverse lights, HUD gear, and camera behavior.
- Tuned raycast suspension using sprung mass, natural frequency, and damping;
  added bounded anti-roll and force limits.
- Added F7 physics visualization, expanded driving telemetry, and regression
  coverage for world placement, reversing, suspension, bumps, and tree impacts.
- Captured rendered road, reverse, settled, and tree-impact gameplay evidence.

## 0.1.0 — Development build

- Created the initial playable Port Aster driving slice and original ASTER C100.
- Added procedural roads, districts, landmarks, buildings, city furniture,
  camera modes, HUD/minimap, day/night and weather controls, basic settings,
  and profile persistence.
- Added a headless integration smoke test and graphical gameplay capture mode.
- Added project context, development history, and reference/test notes.
- Added a deterministic downtown capture spawn, reduced small-prop shadow cost,
  and tightened the default chase-camera distance.

This is an early prototype; the remaining systems and visual polish are tracked
in `PROJECT_CONTEXT.md`.
