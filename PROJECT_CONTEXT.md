# urban_riding Project Context

## Project

**urban_riding** is an original, offline open-world driving sandbox made with
Godot 4.x and GDScript. Port Aster and the OSM-derived Hatirjheel district ship with
the project. Tideway Keys and Liberty City are selectable with their local
packages installed. See docs/MAP_SYSTEM.md and docs/MAP_INTEGRATION_REPORT.md.
The game uses GL Compatibility to support integrated graphics.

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
- A shared `MapWorld` interface and `MapDefinition` resources support runtime
  map selection. Port Aster retains its legacy profile; Hatirjheel has a
  separate profile path and visible OSM attribution.
- A reusable procedural waterfront Ferris wheel (`scenes/landmarks/FerrisWheel.tscn`)
  is placed on all four maps with 90-second delta rotation, upright counter-rotated
  cabins, structural collision, two-tier LOD, shared MultiMesh batches and
  automatic animated night LEDs. See `docs/FERRIS_WHEEL.md`.
- Hatirjheel imports 2,014 road polylines, 38,237 building outline pieces,
  water/park geometry, lamps, trees, a map atlas, and a water-boundary mask.
  Bridge-tagged roads have inferred smooth elevation profiles and matching
  deck/rail collision. Added original procedural tea-stall, Bangla-sign,
  parked CNG/rickshaw/bus, pedestrian, fountain, and water-taxi details.
- `tests/multimap_integration_test.gd` checks map loading, driving on both
  maps, repeated switching, paused switching, independent save contents, and
  a raised Modhubag Bridge collision query.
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

Both cities and the ASTER C100 remain procedural low-poly prototypes. Visual
quality, building detail, local-content placement, and rendered Bangla glyphs
need further review. Hatirjheel bridge elevations are inferred; complete
overpass connectivity, all route approaches, and sustained driving across
bridges are not yet verified. Three lightweight local traffic actors shuttle
on selected mapped roads with left-hand lane offsets, but there are no
intersections, collision/avoidance, or signals. Pedestrians are static;
pedestrian navigation, water-taxi interaction, GPS route planner, audio,
vehicle damage, and vehicle collection are absent. The water taxi is a simple
visual shuttle. World streaming is not implemented; collision-chunk toggling is
tested, but not real chunk unloading and reloading.

Headless tests cover four maps and repeated switching, and rendered
Port Aster/Hatirjheel captures have been inspected. Hatirjheel remains visually
sparse; Bangla glyph quality, night/rain appearance, and target-GPU performance
still need verification. Settings persistence and zero-volume mute have focused
coverage; individual resolution/fullscreen/VSync, time/weather, graphics, and
controller controls remain open. Save recovery has focused tests; malformed
and unsafe-transform edge cases, input accessibility, traffic signals,
performance profiles, and release exports remain open.

## Continue from here

Preserve all playable maps and their original content; extend them
incrementally. First check `DEVELOPMENT_LOG.md`, `docs/MULTI_MAP_REQUIREMENTS.md`,
`docs/GAMEPLAY_TEST_RESULTS.md`, `docs/PERFORMANCE.md`, and the current Git
worktree. After each substantial implementation milestone, record what changed
and what was actually verified. Do not describe a planned or partial feature as
complete.
