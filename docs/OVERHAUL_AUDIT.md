# urban_riding Overhaul Audit

## Baseline

- Audit date: 2026-12-28.
- Repository: `jitu72/urban_riding`.
- Default branch: `main`, at `ae17858ef70c6b7552f75b10c5027e25c839048e`.
- Development branch: `feature/urban-riding-overhaul`, created at that same
  default-branch revision.
- Engine: Godot 4.7.2, GL Compatibility.
- Host observed: Fedora 44, Wayland, Mesa 26.3.2, AMD Radeon integrated
  graphics. The operating-system display reported a 3072x1728 render target.
- Tracked worktree was clean before branch creation. Existing untracked paths
  `https:/`, `master/`, `scripts/world_v1/`, and `urban_riding/` are preserved.

## Existing implementation

- `scenes/main.tscn` instantiates `scripts/core/main.gd`; the main script builds
  the world, ASTER C100, camera, HUD, input map, and save profile at runtime.
- The game has one custom `RigidBody3D` car with raycast suspension and a
  four-state automatic forward/reverse transmission.
- `scripts/world/world_generator.gd` owns the six Port Aster districts, road
  graph/segments, buildings, landmarks, furniture, vegetation placement,
  collision chunks, weather, and day/night environment.
- Current generated network: 358 individual road segments across 41
  graph-route arrays, six landmarks, 347 buildings, and 566 trees for default
  seed 4078. Earlier notes mistakenly counted route arrays as road segments
  and recorded an incorrect tree total.
- Roads and roadside details use generated meshes and MultiMesh batches.
  Buildings, vehicle, and vegetation are procedural; the asset manifest
  confirms no third-party content or imported models are bundled.
- The HUD is assembled in code. The minimap redraws the road graph on update.
  The full map is currently a static HUD page, not an interactive navigation
  state.
- There is no moving traffic, pedestrian system, real chunk streaming, audio
  system, vehicle collection, route planner, or export configuration.

## Baseline checks

The following checks ran before source changes on this branch:

| Check | Result |
| --- | --- |
| Godot editor import/parse | Completed; emitted duplicate UID warnings for the preserved untracked `scripts/world_v1/` copies of the world scripts. |
| `driving_smoke_test.gd` | Passed; 358 individual road segments across 41 route arrays, six landmarks, acceleration, braking, reverse, recovery. |
| `world_vegetation_test.gd` | Passed; four-seed deterministic placement checks and chunk collision toggle. The accurate default-seed count is 566 trees; earlier documentation's 135/488 totals were incorrect. |
| `tree_collision_test.gd` | Passed; impacts at 10/30/60/100 km/h did not tunnel through the tested trunk. |
| `vehicle_regression_test.gd` | Passed; 30-second settle, transmission transitions, reverse uphill, reset, bump and cornering checks. |
| `road_ramp_stability_test.gd` | Passed its numerical thresholds, but still embeds an old synthetic ramp profile in source and does not establish that it is testing a current named road. Replace it with controlled fixtures and a separate real-road probe. |
| `vehicle_physics_diagnostics.gd --quick` | Ran, but intentionally shortened phases and did not reach speed targets; not a valid maximum-speed benchmark. |
| Graphical gameplay capture | Launched the actual game. Captured 3072x1728 at 58.4 FPS average, 18.06 ms p95, 296 draw calls, 1.81 ms physics. The captured world had advanced to 22:54 and appeared dark and sparse; capture time/weather were not deterministic at baseline. |

These are local observations, not platform-wide performance claims. The
baseline capture is `artifacts/screenshots/overhaul/before/09_downtown_day.png`.
An earlier draft of this audit incorrectly recorded 41 road segments and 135
trees; the values above reflect the observed project data.

## Confirmed defects and design risks

1. `_debug_accumulator` is checked but never incremented, so F3 telemetry does
   not refresh.
2. Reset from the pause page changes the HUD but does not unpause the tree;
   the queued physics recovery can remain pending.
3. The full-map action replaces the page without pausing gameplay. Its close
   action is wired to `resume`, which incorrectly resumes when opened from the
   pause page.
4. The save profile writes rotation but startup restores only position.
   Position validation only checks broad numeric bounds, not safe road
   placement. Fixed with saved orientation restoration and nearest-road
   fallback; focused regression verifies restoration on a valid road spawn.
5. `SaveManager` writes a backup but never tries it after an invalid/missing
   primary. The caller displays “DRIVE SAVED” without checking the write
   result. Fixed with schema/type validation, migration, backup recovery,
   validated temporary writes, and honest result messaging.
6. Vehicle telemetry is throttled using wall-clock milliseconds rather than
   fixed simulation delta and does not force immediate emission on gear change.
   Fixed and regression-tested using simulation-delta accumulation and
   immediate gear updates.
7. Camera orbit has no automatic recentering or configurable recenter bounds.
   Fixed with configurable delay/smoothing, optional recentering, and cockpit
   yaw/pitch limits; focused regression verifies recentering and yaw limits.
8. Settings are a small prototype subset. Zero volume is clamped above silence,
   persistence depends on an explicit profile save, and graphics/audio/input
   options from the requirements are absent. Persistence and true zero-volume
   master mute are fixed and tested; the full settings matrix remains
   incomplete.
9. Ramp regression uses hard-coded world coordinates and a locally defined
   height profile; it needs a deterministic test track plus a separately
   derived current-road test. Replaced with a deterministic controlled track
   and a road selected by its current route name.
10. The full game currently has a single vehicle and sparse procedural art.
    No valid third-party asset has been integrated.

The editor's duplicate UID warnings originate from the untracked
`scripts/world_v1/` copies. Their contents are not modified by this audit.

## Follow-up verification

The current revision passes `overhaul_state_regression_test.gd`,
`save_recovery_test.gd`, `vehicle_regression_test.gd`,
`road_ramp_stability_test.gd`, `driving_smoke_test.gd`,
`world_vegetation_test.gd`, and `tree_collision_test.gd`. The controlled ramp
trace reported a 0.0206 m height range, 0.0764 rad/s peak angular speed, and
4/4 grounded wheels; its bump peak was 0.316 m/s. The separately derived
`Port Aster Link` trace retained 4/4 grounded wheels.

After the fixes, the actual game was launched with graphical GL Compatibility
rendering and captured at 3072x1728 in
`artifacts/screenshots/urban_riding_downtown_day.png`. The capture shows noon,
clear weather, readable downtown geometry, road markings, the player vehicle,
and active HUD; the procedural vehicle and city still need substantial art
detail. The warmed capture reported 60.0 FPS average, 16.67 ms p95 frame time,
419 draw calls, and 1.94 ms physics time. This is a single local
display-limited observation, not a hardware-wide performance claim.
