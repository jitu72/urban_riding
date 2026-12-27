# urban_riding Project Context

## Project

**urban_riding** is an original, offline open-world driving sandbox made with
Godot 4.x and GDScript. The current playable slice is set in Port Aster, a
procedurally assembled coastal city. The game uses GL Compatibility to support
integrated graphics.

## Current implementation

- One original ASTER C100 hatchback with a custom rigid-body driving controller,
  raycast suspension, steering, acceleration, service braking, reverse,
  handbrake, vehicle recovery, and paint selection.
- Port Aster contains six named districts and landmarks, a generated connected
  road graph, road markings, sidewalks, street furniture, buildings, parked
  vehicles, vegetation, water, and day/night and weather controls.
- Chase, hood, and cockpit camera modes; HUD, minimap, pause/settings menus,
  save/load profile, and a debug overlay.
- Headless smoke coverage checks scene/world generation, acceleration, braking,
  reverse, and recovery.
- A graphical capture mode saves a 1600x900 gameplay image under
  `artifacts/screenshots/` and reports a short runtime performance sample.

## Verified status

The critical driving fixes are implemented and covered by headless regressions:
seeded road-clear vegetation placement, chunked trunk collision, automatic
forward/reverse shifting, and mass-tuned raycast suspension. Four world seeds
produce zero invalid tree placements; reverse tests include uphill driving;
tree impact tests cover 10-100 km/h; and a 30-second stationary test remains
settled. See `docs/TEST_RESULTS.md` for measured results and remaining coverage
limits.

A fresh graphical run on the local AMD Radeon integrated GPU using Godot 4.7.2
/ Mesa Compatibility rendering captured 1600x900 road, reverse, settled, and
tree-impact gameplay frames. One warmed-up sample measured 58.7 FPS average,
16.67 ms p95 frame time, 284 draw calls, and 1.15 ms physics time. This is a
local, single-run, display-refresh-limited observation, not a platform-wide
performance guarantee.

## Known gaps

The city and car are procedural low-poly prototypes; buildings and street
furniture remain sparse in some views, and visual polish is below the intended
final quality. There is no moving traffic simulation, route navigation, audio
system, vehicle damage, or vehicle collection yet. World streaming is not
implemented; collision-chunk toggling is tested, but not real chunk unloading
and reloading. The elevated-road bump regression is controlled and does not
replace a broad road-seam, bridge-transition, or multi-vehicle stability suite.
Weather, traffic signals, settings, save recovery, input accessibility,
performance profiles, and release exports need further implementation and
verification.

## Continue from here

Preserve the playable systems and their original content; extend them
incrementally. First check `DEVELOPMENT_LOG.md`, `docs/TEST_RESULTS.md`,
`docs/PERFORMANCE.md`, and the current Git worktree. After each substantial
implementation milestone, record what changed and what was actually verified.
Do not describe a planned or partial feature as complete.
