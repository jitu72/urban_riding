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

The critical driving and environment fixes are implemented and regression
tested: seeded road-clear vegetation placement, chunked trunk collision,
automatic forward/reverse shifting, and mass-tuned raycast suspension. A
follow-up physics trace found and fixed an incorrect coordinate conversion in
the suspension damper's point-velocity query. The ramp regression now stays
within 0.025 m of the road profile at 60 km/h, retains all four wheel contacts,
and peaks at 0.217 rad/s angular speed; the prior trace lost contacts and
reached 2.006 rad/s. Four vegetation seeds produce zero placement violations,
reverse tests include uphill driving, and tree impacts cover 10-100 km/h.
See `docs/TEST_RESULTS.md` for measured results and remaining coverage limits.

A fresh graphical run on the local AMD Radeon integrated GPU using Godot 4.7.2
/ Mesa Compatibility rendering captured 1600x900 cockpit and driving frames.
The latest warmed-up sample measured 58.5 FPS average, 16.67 ms p95 frame
time, 296 draw calls, and 1.24 ms physics time, versus the previous single-run
sample's 58.7 FPS, 284 draw calls, and 1.15 ms physics time. These local,
display-refresh-limited measurements are observations, not a platform-wide
performance guarantee.

## Known gaps

The city and car are procedural low-poly prototypes; buildings and street
furniture remain sparse in some views, and visual polish is below the intended
final quality. The suspension regression covers the elevated Port Aster Link,
but not every road-segment seam, vehicle configuration, or high-speed turn.
There is no moving traffic simulation, route navigation, audio system, vehicle
damage, or vehicle collection yet. World streaming is not implemented;
collision-chunk toggling is tested, but not real chunk unloading and reloading.
Weather, traffic signals, settings, save recovery, input accessibility,
performance profiles, and release exports need further implementation and
verification.

## Continue from here

Preserve the playable systems and their original content; extend them
incrementally. First check `DEVELOPMENT_LOG.md`, `docs/TEST_RESULTS.md`,
`docs/PERFORMANCE.md`, and the current Git worktree. After each substantial
implementation milestone, record what changed and what was actually verified.
Do not describe a planned or partial feature as complete.
