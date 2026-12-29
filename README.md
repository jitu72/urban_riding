# urban_riding

An original offline driving sandbox built with Godot 4.x and GDScript. It
ships with Port Aster and Hatirjheel (Dhaka). Tideway Keys and Liberty City
use optional local packages. This is a playable prototype, not a finished game.

## Run

Open the project in Godot 4.7 or later, or launch it from a terminal:

```sh
godot --path .
```

Choose **Continue Driving** to restore the current profile, or **Free Drive** to choose a start. For an immediate driving session:

```sh
godot --path . -- --start-driving
```

Choose **Change Map** in the menu or pause screen. To launch a specific map:

```sh
godot --path . -- --map=hatirjheel_dhaka --start-driving
godot --path . -- --map=port_aster --start-driving
godot --path . -- --map=tideway_keys --start-driving
```

Port Aster retains its existing profile; every other map uses a separate
profile. Every map features a procedurally generated, animated waterfront
Ferris wheel with night LEDs; see [Ferris wheel](docs/FERRIS_WHEEL.md).
Both supplied map datasets stay local pending redistribution review.
See [installation and controls](docs/MAP_SYSTEM.md) and [adding maps](docs/ADDING_NEW_MAPS.md).
To import extracted packages after the initial editor scan, run

```sh
godot --headless --path . --script res://tools/import_local_maps.gd
godot --headless --path . --editor --quit
godot --path . -- --map=liberty_city --start-driving
```

Hatirjheel's OSM-derived data is licensed under ODbL 1.0; retain the
attribution in `assets/maps/hatirjheel/MAP_LICENSE.md`.
When exporting, include `assets/maps/hatirjheel/dhaka.json` in the
non-resource file filter; Godot reads this geographic database as JSON.

## Controls

| Input | Action |
| --- | --- |
| W / A / S / D | Accelerate / steer / brake or reverse / steer |
| Space | Handbrake |
| C / V | Change camera / look behind |
| Q / E / X | Left indicator / right indicator / hazards |
| L | Headlights |
| R | Recover vehicle |
| Escape | Pause |
| Tab | Change map |
| F | Toggle fullscreen |
| F3 / F4 / F5 / F6 | Debug overlay / weather / time / HUD |
| M | Full map |

## Development checks

```sh
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/driving_smoke_test.gd
godot --headless --path . --script res://tests/multimap_integration_test.gd
godot --path . --script res://tests/vehicle_regression_test.gd
godot --path . --script res://tests/road_ramp_stability_test.gd
godot --path . --script res://tests/vehicle_cockpit_capture.gd
godot --path . --script res://tests/ferris_wheel_test.gd
```

The ramp and cockpit checks require graphical rendering. The cockpit test
writes captures to `artifacts/screenshots/vehicle_overhaul/`. For a
deterministic downtown capture and short performance sample, use:

```sh
godot --path . -- --start-driving --drive-test --capture
```

The capture is written to `artifacts/screenshots/urban_riding_downtown_day.png`.
See `docs/MULTI_MAP_REQUIREMENTS.md` for feature status,
`docs/MAP_ARCHITECTURE.md` for the shared map contract and
`docs/LIBERTY_CITY_IMPORT.md` for local Liberty City data handling,
`docs/GAMEPLAY_TEST_RESULTS.md` and `docs/PERFORMANCE.md` for checks and
limitations, `docs/ASSET_MANIFEST.md` for asset provenance,
`PROJECT_CONTEXT.md` for current scope, and `DEVELOPMENT_LOG.md` for progress.
