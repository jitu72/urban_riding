# Local Liberty City data

Liberty City is an optional local map. Its supplied navigation data is adapted
from external vehicle-link and district datasets, and redistribution rights
have not been verified. The map JSON, atlas, and water mask are therefore
excluded from this repository. Keep them out of distributed exports.

After the initial editor scan, with the supplied package at
`urban_riding_Liberty_City/map/`, run:

```sh
godot --headless --path . --script res://tools/import_local_liberty_city.gd
godot --headless --path . --editor --quit
```

The importer copies only `liberty.json`, `atlas.png`, and `lake.png` to
`maps/liberty_city/`; that destination is ignored by Git. It does not import
the standalone project, scripts, global classes, or resource UIDs. The main
project registers Liberty City only when all three local files are available
and the JSON identifies the expected map, 22,004 road rows, 2,086 buildings,
and seven stops.

Coordinates use source X and negative source Y as Godot X and Z. Bounds are
3000, 800, 4800, and 3600 metres. Supplied road crossings are flattened; no
geographical elevation is inferred. Buildings and road geometry are
approximations, and disconnected secondary paths are not included.
