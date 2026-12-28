# urban_riding Overhaul Progress

## Session state

- Branch: `feature/urban-riding-overhaul`.
- Base/default branch: `main`.
- Base commit: `ae17858ef70c6b7552f75b10c5027e25c839048e`.
- Latest verified commit at start: `ae17858ef70c6b7552f75b10c5027e25c839048e`.
- Remote feature branch: not yet pushed.
- Default branch remains unchanged.
- Existing untracked paths are preserved: `https:/`, `master/`,
  `scripts/world_v1/`, and `urban_riding/`.

## Milestones

| Milestone | Status | Evidence / next action |
| --- | --- | --- |
| 01 Repository audit, branch, baseline | COMPLETE AND VERIFIED | Branch created from fetched `origin/main`; baseline tests, graphical capture, environment, tool versions, actual world counts, and preserved working-tree paths recorded in `OVERHAUL_AUDIT.md`. |
| 02 Confirmed defects and obsolete test repair | CORE FIXES IMPLEMENTED AND VERIFIED | Regression checks cover debug refresh, pause-reset, map state restoration, saved orientation, save recovery, telemetry cadence/gear updates, camera recentering, and settings persistence/zero-volume mute. Full settings/control and general defect audits remain incomplete. |
| 03 Stable physics and deterministic fixtures | FIXTURE AND ROUTE CHECKS COMPLETE | Controlled test track and current named-route probe pass without threshold relaxation. Broader surface, speed, seam, and handling coverage remains open. |
| 04 Licensed vehicle models and cockpit | PENDING | No third-party assets bundled; research licenses before any integration. |
| 05 Vehicle collection and garage | PENDING | One procedural ASTER C100; current garage only selects paint. |
| 06 Environment assets and architecture | PENDING | Current art is procedural; acquire only verified redistributable assets. |
| 07 Terrain, road network, districts | PENDING | Six districts, 358 individual road segments across 41 route arrays; substantial terrain/road detail remains. |
| 08 Lighting, weather, graphics | PENDING | Basic cycle/weather exists; graphical baseline reveals dark/sparse capture at saved time. |
| 09 Traffic and signals | PENDING | No moving traffic simulation. |
| 10 Pedestrians | PENDING | No pedestrian system. |
| 11 Audio | PENDING | No authored gameplay audio or channel mixer. |
| 12 UI/settings/accessibility | PENDING | Prototype pages exist; many required options and responsive checks are absent. |
| 13 GPS and interactive map | PENDING | Current full map is static; state handling is defective. |
| 14 Activities | PENDING | No activities. |
| 15 Streaming and optimization | PENDING | Full world generated at startup; no actual chunk streaming. |
| 16 Automated suite | CORE REGRESSION RUNNER ADDED | `tests/run_regression_suite.sh` runs the focused state/save/vehicle/world suite and exits on any failed Godot script. It does not yet cover audio, navigation, traffic, activities, or all settings. |
| 17 Graphical play and visual review | IN PROGRESS | Actual baseline and post-fix gameplay captures were inspected; art quality and broader district review remain open. |
| 18 Linux/Windows exports | PENDING | No export presets or verified builds. |
| 19 Documentation and remote branch | PENDING | Baseline docs added; commit and feature-branch push remain. |

## Completed in this continuation

- Corrected the audit's road, building, and tree count errors: 358 road
  segments, 41 route arrays, 347 buildings, and 566 default-seed trees.
- Replaced the obsolete ramp coordinates with a deterministic fixture and a
  route selected from current world data.
- Fixed and regression-tested F3 refresh, map/pause/reset transitions, save
  recovery and result messaging, saved orientation fallback, simulation-time
  telemetry, camera recentering, and zero-volume/settings persistence.
- Re-ran the focused regression suite, smoke test, four-seed vegetation test,
  tree collision test, and graphical gameplay capture.
- Added a telemetry regression verifying gear is emitted immediately and the
  normal update cadence advances using simulation delta.
- Added and ran `tests/run_regression_suite.sh`; all seven included Godot
  regression scripts passed.

## Remaining work

1. Expand save, settings, and safe-spawn failure-path coverage and add tests
   for systems not yet present.
2. Verify the complete settings matrix and inspect the map/reset behavior
   through graphical interaction.
3. Continue the larger gameplay work: data-driven vehicle collection and
   handling, licensed assets, environment detail, traffic, audio, GPS, and
   gameplay activities.
4. Profile representative routes/settings and verify Linux/Windows exports.
5. Update these docs after each substantial implementation milestone; commit
   only intended files on the feature branch and request approval before push.
