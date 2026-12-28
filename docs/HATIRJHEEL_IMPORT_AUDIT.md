# Hatirjheel import audit

## Imported files

| File | Use | Provenance |
| --- | --- | --- |
| `assets/maps/hatirjheel/dhaka.json` | Roads, bridge flags, buildings, parks, water, labels, trees, and lamps | Adapted OSM extract; ODbL 1.0 |
| `assets/maps/hatirjheel/atlas.png` | In-game minimap and full map | Derived from the OSM database |
| `assets/maps/hatirjheel/lake.png` | Water-boundary/reset mask | Derived from the OSM database |
| `assets/maps/hatirjheel/MAP_LICENSE.md` | Attribution, license, projection, and limitations | Carries the source project's OSM notice |

## Data inventory

The imported database reports 2,014 road polylines, of which 76 are marked as
bridges; 38,237 building outline pieces; 3,344 procedural tree placements; and
954 streetlight placements. The road figure counts mapped polyline pieces,
not unique named streets. Building outlines can represent fragments of one
building; their height may be tagged, estimated from floor count, or generated.

The source extraction covers an approximate 5,200 m by 3,400 m rectangle. It
uses a local tangent-plane approximation centered at 90.413 E, 23.759 N and
one game unit per metre. Coastline, water, and building outlines are simplified
for gameplay. Polygon holes and complex multipolygons can be missing. Road
widths and game elevations are estimates; the data is not suitable for
navigation.

## Adaptations and known limits

- Bridge-tagged road profiles are sampled at roughly 16 m intervals. The
  game applies eased approach ramps and matching deck/rail collision. Deck
  heights are inferred from bridge type and way length; they are not sourced
  from surveyed elevation tags.
- Static ground remains beneath roads. Bridge decks are separate collision
  bodies; complete overpass junction topology and every approach still need
  graphical and drive testing.
- The mask is used for water recovery and the local water-taxi placement.
- Buildings, lamps, trees, local traffic props, signs, tea stall, fountain,
  and water taxi models are procedural game content, not copied OSM assets.
- Visible OSM attribution is shown during Hatirjheel gameplay. Preserve the
  ODbL notice and database share-alike terms when redistributing map data.

See `assets/maps/hatirjheel/MAP_LICENSE.md` for the full notice.
