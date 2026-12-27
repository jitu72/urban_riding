# urban_riding

An original offline driving sandbox set in Port Aster, built with Godot 4.x and
GDScript. The current build is a playable prototype, not a finished game.

## Run

Open the project in Godot 4.7 or later, or launch it from a terminal:

```sh
godot --path .
```

Press **Drive** in the main menu. For an immediate driving session:

```sh
godot --path . -- --start-driving
```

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
| F | Toggle fullscreen |
| F3 / F4 / F5 / F6 | Debug overlay / weather / time / HUD |
| M | Full map |

## Development checks

```sh
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/driving_smoke_test.gd
```

Run a deterministic gameplay capture and short performance sample on a
graphical desktop:

```sh
godot --path . -- --start-driving --drive-test --capture
```

The capture is written to `artifacts/screenshots/urban_riding_downtown_day.png`.
See `docs/TEST_RESULTS.md` and `docs/PERFORMANCE.md` for the latest verified
checks and limitations, `docs/ASSET_MANIFEST.md` for asset provenance,
`PROJECT_CONTEXT.md` for current scope, and `DEVELOPMENT_LOG.md` for progress.
