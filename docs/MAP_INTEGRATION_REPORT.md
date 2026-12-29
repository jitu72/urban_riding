# Four-map integration report

## Findings on 2026-12-29

The existing feature/multi-map-expansion worktree already had a partial
integration. The root project retains the vehicle, camera, traffic support,
save manager, HUD and original map IDs. The extracted projects remain intact.
The new packages use data-only imports. See [installation](MAP_SYSTEM.md)
and [extension guide](ADDING_NEW_MAPS.md).

| Map | Source audit | Runtime verification |
|---|---|---|
| Port Aster | Original procedural roads, generated SVG preview | Legacy profile, central start, tree and wall impacts |
| Hatirjheel, Dhaka | Original OSM data and traffic | Seven starts, bridge deck alignment, tree and wall impacts |
| Tideway Keys | 68 polylines, 43.386 km, 586 buildings, 2,333 trees and 807 lamps | Seven starts, two channel crossings, barrier, water, tree and wall impacts, 34.35 s timed kilometre |
| Liberty City | 22,004 rows, 193.923 km, 2,086 buildings, 263 district rectangles, 545 trees and 613 lamps | Seven starts, water recovery, tree and wall impacts, restart at The Exchange |

Tideway stores places by name. The unfinished loader rejected this dictionary.
The previous Hatirjheel raw start sat under a deck by 2.249 m. The corrected
start derives its height from the nearest generated road. Rendered chase
and cockpit images verified that the road ahead was visible. Other fixes
include crop-relative minimap markers, reset of pending vehicle and camera
state, real window resizing and deferred world disposal.

## Verification scope

See [test results](TEST_RESULTS.md) and [measurements](PERFORMANCE.md).
Twenty numbered PNGs and six supplementary views are in
`artifacts/screenshots/multi_map/` locally. They include actual vehicle,
cockpit, impact, selector, weather, map and loading frames. Some captures
predate the final visual trim and disposal changes. No screenshots or
supplied package datasets are published. A clean archive of the integration
commit started with two maps and passed the four-map loading test after
the local importer copied and verified both data packs.

## Remaining limitations

- The island maps have simplified building shells and level crossings.
  Multiple source paths at the same X,Z cannot represent a true overpass.
  The sprint uses the original two runway markings.
- Generation is split by phase, but initial road batching can stall a frame.
  The selector retains previews. Chunk streaming limits scenery and collisions.
- The tests cover all registered starts and sample road centre lines.
  They do not prove every turn, intersection or connected component is drivable.
  Water tests place the car in open water and verify recovery.
- Desktop automation invoked real control signals and scripted vehicle inputs.
  No physical gamepad was tested. Long tests used separate driving legs with
  resets at starts. No sustained 1080p benchmark or export build was certified.
