# urban_riding

An original offline driving sandbox built with Godot 4.x and GDScript. It
currently contains two playable maps: Port Aster and Hatirjheel, Dhaka. This is
a playable prototype, not a finished game.

## Run

Open the project in Godot 4.7 or later, or launch it from a terminal:

```sh
godot --path .
```

Press **Drive** in the main menu. For an immediate driving session:

```sh
godot --path . -- --start-driving
```

Choose **Change Map** in the menu or pause screen. To launch a specific map:

```sh
godot --path . -- --map=hatirjheel_dhaka --start-driving
godot --path . -- --map=port_aster --start-driving
```

Port Aster retains its existing profile; Hatirjheel uses a separate profile.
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
```

The ramp and cockpit checks require graphical rendering. The cockpit test
writes captures to `artifacts/screenshots/vehicle_overhaul/`. For a
deterministic downtown capture and short performance sample, use:

```sh
godot --path . -- --start-driving --drive-test --capture
```

The capture is written to `artifacts/screenshots/urban_riding_downtown_day.png`.
See `docs/MULTI_MAP_REQUIREMENTS.md` for feature status,
`docs/MAP_ARCHITECTURE.md` for the shared map contract,
`docs/GAMEPLAY_TEST_RESULTS.md` and `docs/PERFORMANCE.md` for checks and
limitations, `docs/ASSET_MANIFEST.md` for asset provenance,
`PROJECT_CONTEXT.md` for current scope, and `DEVELOPMENT_LOG.md` for progress.
