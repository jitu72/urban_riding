# Multi-map requirements checklist

Status reflects code and checks in this branch; `PENDING GRAPHICAL VERIFICATION`
is not a completion claim.

| Requirement | Status | Evidence / remaining work |
| --- | --- | --- |
| Preserve Port Aster and add Hatirjheel, Dhaka | IMPLEMENTED | Both map resources resolve to independent `MapWorld` implementations. Headless regression drives both. |
| Shared architecture and future map support | IMPLEMENTED | `MapDefinition` resources declare ID, display name, world script, bounds, atlas, and capture name. A new map still needs a definition, world implementation, and registry entry. |
| Runtime map switching | IMPLEMENTED | Repeated switch regression covers both directions and switching from a paused selector. |
| Independent map saves | IMPLEMENTED | Port Aster keeps its legacy profile; Hatirjheel uses `user://profiles/hatirjheel_dhaka.cfg`. Isolated profile tests cover transform, paint, time, weather, and settings. |
| Geographic Hatirjheel data | IMPLEMENTED WITH LIMITS | Imported OSM roads, buildings, water, parks, lamps, and trees. Projection and simplified geometry are approximate; see `HATIRJHEEL_IMPORT_AUDIT.md`. |
| Elevated bridges and flyovers | PARTIALLY IMPLEMENTED | Bridge-tagged ways receive graded elevation and matching deck/rail collision. Modhubag Bridge elevation/collision is tested. Heights are inferred, and all junctions/routes still need visual and drive testing. |
| Bangladesh-style architecture and Bangla signage | PARTIALLY IMPLEMENTED | OSM building outlines plus original procedural tea stall and signs. Verify Bengali glyph shaping and placement in rendered gameplay. |
| CNGs, cycle rickshaws, and local buses | PARTIALLY IMPLEMENTED | Original parked low-poly examples and one moving actor of each type follow selected mapped roads. Vehicle collision and interaction are not implemented. |
| Left-hand traffic | PARTIALLY IMPLEMENTED | The three simple traffic actors use direction-aware left-side lane offsets. Intersections, signals, right-of-way, overtaking, and network-wide traffic remain open. |
| Pedestrians | PARTIALLY IMPLEMENTED | A few static decorative figures; no pedestrian animation, navigation, or interactions. |
| Water taxi | PARTIALLY IMPLEMENTED | A small animated visual shuttle follows a bounded water-mask-checked path; no steering, collision, or passenger gameplay. |
| Decorative fountain | IMPLEMENTED | Procedural fountain at the mapped amphitheatre plaza. |
| Night lighting and monsoon weather | IMPLEMENTED; VISUAL CHECK OPEN | Existing world cycle, street lamps, wet-road shader, and rain particles are retained. Night/rain screenshots and performance still need review. |
| Audio, GPS navigation, and route guidance | NOT STARTED | No audio system or route planner is present. |
| Integrated-GPU performance | PENDING HARDWARE VERIFICATION | Needs repeatable Hatirjheel captures in representative areas on the target hardware. |
| Graphical driving and visual correction | PARTIALLY VERIFIED | Both maps have rendered gameplay captures and were inspected. Hatirjheel remains visually sparse and needs further correction and review. |

Preserve these statuses until focused checks provide the listed evidence.
