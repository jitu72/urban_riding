# Multi-map implementation progress

## 2026-12-28 — Shared runtime and first Hatirjheel integration

- Added the shared `MapWorld` contract and data-driven map definitions for
  Port Aster and Hatirjheel, Dhaka.
- Added runtime map switching, a map selector, map-specific profile paths, and
  atlas-aware minimap/full-map drawing while retaining Port Aster's legacy save.
- Imported the OSM-derived Hatirjheel database, atlas, and water mask with an
  ODbL attribution file and visible in-game attribution.
- Added smooth sampled elevation profiles and deck/rail collision for
  bridge-tagged roads. Heights are reasonable gameplay estimates, not measured
  elevations. The named Modhubag Bridge deck and collider pass a physics ray.
- Added original procedural tea-stall, Bangla-sign, parked CNG,
  cycle-rickshaw, bus, pedestrian, fountain, and water-taxi details. One CNG,
  cycle rickshaw, and bus now move along selected mapped road segments using
  direction-aware left-hand lane offsets. This is basic shuttle traffic without
  intersections, collision, signals, or avoidance.
- Added a regression that drives both maps, repeats map switching, tests
  independent profile contents, checks bridge collision, and switches from a
  paused map selector.

### Verified

- Godot 4.7.2 headless editor import and script parsing.
- `tests/multimap_integration_test.gd`: both maps loaded; the test vehicle
  moved 5.2 m in Port Aster and 6.2 m in Hatirjheel; four repeated switches
  passed; a 3.81 m Modhubag deck was hit by the matching collision query; and
  paused-selector switching restored pause state. All three traffic actors
  moved during the test.

### Not yet verified

- Bengali font glyph rendering, night/rain visuals, sustained-drive stability
  on elevated spans, full route continuity, complete traffic/pedestrian
  simulation, audio/GPS, and target-GPU performance.
- The source workspace contains unrelated untracked directories. Keep them
  intact and out of any commit.
