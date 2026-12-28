# urban_riding Overhaul Requirements

Source: owner-provided “URBAN_RIDING — COMPLETE GAME OVERHAUL MASTER PROMPT”,
2026-12-28. This checklist tracks the complete scope without treating
unimplemented work as delivered.

## Project and delivery constraints

- [ ] Preserve the existing playable Godot project, original Port Aster content,
  working systems, user files, and `urban_riding` / `URBAN RIDING` branding.
- [ ] Develop on `feature/urban-riding-overhaul`; base it on the latest default
  branch; never force-push, push to default, or merge without authorization.
- [ ] Use typed GDScript and maintain Godot 4.7, Linux/Windows, offline, and GL
  Compatibility support.
- [ ] Establish and document fresh automated, graphical, visual, and performance
  baselines before making major changes.
- [ ] Keep audit, progress, known issues, architecture, requirements, asset
  provenance, gameplay verification, performance, controls, build, and visual
  review documentation current.

## Existing systems and confirmed defects

- [x] Replace obsolete hard-coded ramp testing with repeatable controlled
  physics fixtures and separately validate real generated roads.
- [x] Repair live F3 debug refresh and include runtime/world/vehicle information.
- [x] Correct pause-reset and map open/close state transitions.
- [ ] Restore and validate saved position/orientation; recover safely when stale.
- [x] Validate saves, load backups, migrate schemas, write atomically, and report
  save failures honestly.
- [ ] Make telemetry simulation-time based and synchronize HUD, gear, lights,
  cockpit, audio, and camera state.
- [x] Add configurable smooth camera recentering and sensible cockpit limits.
- [ ] Verify and persist settings; zero volume must mean silence.
- [ ] Audit runtime/resource/input/collision/UI/state/performance defects and
  document each confirmed root cause.

## Driving, vehicles, and cockpit

- [ ] Preserve and measure the custom raycast suspension; test settling,
  acceleration, braking, reverse, grades, turns, bumps, seams, curbs, wet and
  off-road surfaces, maximum speed, and recovery.
- [ ] Add data-driven surface response and configurable traction, ABS, steering,
  and stability assists without physics shortcuts.
- [ ] Integrate licensed, visually coherent vehicle models through a reusable
  visual adapter; preserve physics independently of presentation.
- [ ] Implement eight distinct data-driven vehicles and a functional garage,
  paint/customization, selection, and persistence.
- [ ] Improve cockpit glass, eye points, gauges, steering, mirrors, lighting,
  wipers, FOV/seat/camera adjustment, and all four camera views.

## Port Aster world and rendering

- [ ] Preserve the six districts while adding distinctive architecture,
  geography, landmarks, props, and coherent coastal-city art direction.
- [ ] Use one authoritative road model for rendering, collision, routing,
  minimap, recovery, placement, and activities; support curves, grade,
  intersections, bridges, tunnels, service roads, and parking.
- [ ] Keep vegetation/prop exclusion deterministic and road-footprint based;
  maintain efficient trunk and substantial-prop collision.
- [ ] Improve materials, lighting, day/night, weather, rain/wipers, wet grip,
  water, streetlights, tunnels, and integrated-GPU performance.
- [ ] Research each individual asset's redistribution license; record author,
  source, license, local path, modifications, attribution, and checksum.
- [ ] Never integrate ripped commercial content, unclear-license content, or
  assets requiring external runtime downloads.

## Living world, audio, interface, and gameplay

- [ ] Implement lane-aware pooled traffic, signals, intersections, roundabouts,
  following, obstacle response, and adjustable density.
- [ ] Implement lightweight licensed pedestrian behavior and crossings.
- [ ] Add original/licensed vehicle and environmental audio with working saved
  channel volumes and mute.
- [ ] Improve menu, HUD, garage, settings, map, controller navigation,
  accessibility, and responsive layouts; every displayed control must work.
- [ ] Add road-aware GPS, interactive map, waypoints, reachable routes,
  directions, and rerouting.
- [ ] Add optional time trials, drift zones, speed traps, parking, delivery,
  taxi, races, discovery, and photo mode with persistent records.
- [ ] Preserve offline free-drive play and avoid real-money systems.

## Validation and release

- [ ] Add a nonzero-on-failure automated test runner covering project, vehicle,
  world, UI, save, audio, navigation, traffic, and activities.
- [ ] Exercise the actual graphical game, inputs, physics, UI, collision,
  districts, settings, and save/load; do not substitute mocks or teleportation
  for driving.
- [ ] Capture and inspect before/after screenshots and gameplay sequences.
- [ ] Benchmark repeatable routes with hardware, renderer, preset, duration,
  weather, traffic, frame-time percentiles, memory, draw calls, and physics.
- [ ] Configure Linux and Windows exports; verify builds where templates and
  host platform permit.
- [ ] Commit verified milestones on the feature branch with the owner's
  existing verified identity; verify remote synchronization and keep `main`
  unchanged.

## Milestones

- [ ] 01 Repository audit, feature branch, and baseline.
- [ ] 02 Confirmed defects and obsolete test repair.
- [ ] 03 Stable vehicle physics and deterministic physics fixtures.
- [ ] 04 Licensed vehicle assets and cockpit.
- [ ] 05 Vehicle collection and garage.
- [ ] 06 Environment assets and architecture.
- [ ] 07 Terrain, roads, bridges, tunnels, district identity.
- [ ] 08 Lighting, weather, and graphics.
- [ ] 09 Traffic simulation and signals.
- [ ] 10 Pedestrians.
- [ ] 11 Vehicle and environmental audio.
- [ ] 12 UI, settings, controls, and accessibility.
- [ ] 13 GPS and interactive map.
- [ ] 14 Optional activities.
- [ ] 15 Streaming and performance.
- [ ] 16 Automated regression suite.
- [ ] 17 Graphical gameplay and visual review.
- [ ] 18 Linux and Windows exports.
- [ ] 19 Documentation and verified remote branch.
