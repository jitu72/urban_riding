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
- Chase, hood, and cockpit camera modes; translucent cockpit glass, a driver-eye
  anchor, steering wheel, and live instruments. HUD, minimap, pause/settings
  menus, save/load profile, and a debug overlay remain available.
- Headless smoke coverage checks scene/world generation, acceleration, braking,
  reverse, and recovery.
- A graphical capture mode saves a 1600x900 gameplay image under
  `artifacts/screenshots/` and reports a short runtime performance sample.

## Verified status

The existing driving/environment fixes remain verified: seeded road-clear
vegetation placement, chunked trunk collision, automatic forward/reverse
shifting, and mass-tuned raycast suspension. On the overhaul feature branch,
F3 refresh, pause reset, map state restoration, save backup recovery and
validation, saved orientation restoration, simulation-delta telemetry,
camera recentering, and settings persistence/zero-volume mute have focused
regressions. Obsolete ramp coordinates were replaced by a controlled fixture
and a current named-road trace; the fixture reported 0.0206 m height range,
0.0764 rad/s peak angular speed, and 4/4 grounded wheels at its tested speed.
See `docs/TEST_RESULTS.md` for measured results and remaining coverage limits.

A post-fix graphical run on the local AMD Radeon integrated GPU using Godot
4.7.2 / Mesa Compatibility rendering captured and inspected a 3072x1728
downtown frame. It measured 60.0 FPS average, 16.67 ms p95 frame time, 419
draw calls, and 1.94 ms physics time. This is a single display-limited
observation, not a platform-wide performance guarantee. Older 1600x900
cockpit captures and their historical performance samples remain in
`docs/TEST_RESULTS.md`.

## Known gaps

The city and car are procedural low-poly prototypes; buildings and street
furniture remain sparse in some views, and visual polish is below the intended
final quality. The suspension regression covers the elevated Port Aster Link,
but not every road-segment seam, vehicle configuration, or high-speed turn.
There is no moving traffic simulation, route navigation, audio system, vehicle
damage, or vehicle collection yet. World streaming is not implemented;
collision-chunk toggling is tested, but not real chunk unloading and reloading.
Settings persistence and zero-volume mute now have focused coverage, but
individual resolution/fullscreen/VSync, time/weather, graphics, and controller
controls still need verification. Save recovery has focused tests; malformed
and unsafe-transform edge cases, input accessibility, traffic signals,
performance profiles, assets, and release exports remain open.

## Continue from here

Preserve the playable systems and their original content; extend them
incrementally. First check `DEVELOPMENT_LOG.md`, `docs/TEST_RESULTS.md`,
`docs/PERFORMANCE.md`, and the current Git worktree. After each substantial
implementation milestone, record what changed and what was actually verified.
Do not describe a planned or partial feature as complete.
