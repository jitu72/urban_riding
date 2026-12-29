# Known Issues

Status definitions: COMPLETE AND VERIFIED, IMPLEMENTED, PARTIALLY IMPLEMENTED,
FAILED, BLOCKED, PENDING GRAPHICAL VERIFICATION, PENDING HARDWARE VERIFICATION,
NOT STARTED.

| ID | Status | Issue / verification required |
| --- | --- | --- |
| OVR-001 | COMPLETE AND VERIFIED | F3 timer advances and live output includes performance, vehicle, world, and contact data. The state regression verifies live text and current district/world/vehicle information. |
| OVR-002 | COMPLETE AND VERIFIED | Reset from pause clears the paused state, runs recovery, restores HUD/input, and accepts driving input; covered by state regression. |
| OVR-003 | COMPLETE AND VERIFIED | The map pauses gameplay and restores either driving or the prior pause state; both paths are covered by state regression. |
| OVR-004 | IMPLEMENTED; FAILURE-CASE COVERAGE OPEN | Saved orientation is restored and invalid spawn selection falls back to current road data. The focused test verifies a valid saved orientation; a full matrix of stale, obstructed, water, and malformed transforms remains open. |
| OVR-005 | COMPLETE AND VERIFIED | Schema/type validation, migration, backup recovery, defaults, and invalid-data rejection pass `save_recovery_test.gd`. Interrupted-write/platform edge cases remain untested. |
| OVR-006 | PARTIALLY VERIFIED | Save success/failure messaging, immediate settings persistence, and actual master mute at zero pass focused tests. Resolution/fullscreen/VSync, time/weather, graphics, controller, and every UI control need individual verification. |
| OVR-007 | COMPLETE AND VERIFIED | Telemetry cadence accumulates simulation delta, and gear changes immediately update the signal/cockpit display; regression covers both paths. |
| OVR-008 | COMPLETE AND VERIFIED | Configurable recenter delay/smoothing and cockpit angle limits are implemented; recenter and yaw-limit checks pass. |
| OVR-009 | COMPLETE AND VERIFIED | Obsolete coordinates are removed. A controlled fixture and a route selected by current route name pass their stability thresholds. Other road transitions remain untested. |
| OVR-010 | GRAPHICAL CAPTURE VERIFIED; ART QUALITY OPEN | Capture mode deterministically uses noon/clear conditions. The post-fix 3072x1728 screenshot was inspected; city and vehicle are still procedural and visually sparse. |
| OVR-011 | PARTIALLY IMPLEMENTED | No world streaming, intersection-aware traffic, pedestrian navigation, gameplay audio, route planner, vehicle collection, or activities. Hatirjheel has only three simple shuttle traffic actors and static pedestrians. |
| OVR-012 | PENDING HARDWARE VERIFICATION | The post-fix 3072x1728 capture reported 60.0 FPS average, 16.67 ms p95, 419 draw calls, and 1.94 ms physics. It is a single display-limited sample; repeatable target-resolution profiles are needed. |
| OVR-013 | BLOCKED BY PRESERVED UNTRACKED CONTENT | Godot import reports duplicate global UIDs for `scripts/world_v1/building_factory.gd` and `scripts/world_v1/world_generator.gd`, which are untracked user files. Do not edit or remove them without authorization. |
| MAP-001 | COMPLETE AND VERIFIED | Port Aster and Hatirjheel share `MapWorld`/`MapDefinition`; repeated runtime switching and paused-selector restoration pass `multimap_integration_test.gd`. |
| MAP-002 | COMPLETE; GRAPHICAL CHECK OPEN | Hatirjheel OSM files carry ODbL attribution and gameplay shows the credit. Bengali glyph shaping and placement still need rendered screenshot review. |
| MAP-003 | PARTIALLY VERIFIED | Bridge-tagged roads have smooth inferred elevation and matching deck/rail collision. Modhubag Bridge passes a physics ray; all junctions and complete routes remain unverified. |
| MAP-004 | PARTIALLY IMPLEMENTED | Tea stall, Bangla signs, local vehicle props, static pedestrians, fountain, and animated water-taxi shuttle exist. Bengali glyph shaping and final placement need rendered review. |
| MAP-005 | PARTIALLY IMPLEMENTED | One CNG, cycle rickshaw, and bus move on selected road segments with left-hand lane offsets. No intersections, collision/avoidance, signals, pedestrian navigation, GPS, or audio. |
| MAP-006 | PARTIALLY VERIFIED; QUALITY/PERFORMANCE OPEN | Both maps have rendered gameplay captures; Hatirjheel streetscape remains visually sparse. Night/rain review and repeatable local-GPU profiling remain open. |
| FW-001 | COMPLETE AND VERIFIED | Procedural animated Ferris wheel on all four maps: 90 s rotation, upright cabins, collisions, shadows, 2-tier LOD, night LEDs, shared MultiMesh materials; headless and rendered day/night checks pass (`tests/ferris_wheel_test.gd`). Cabin boarding/interaction and sound are not implemented. |

Baseline test details and exact environment are in `OVERHAUL_AUDIT.md`.
Update this table when an issue is fixed and its focused regression passes.
