# Gameplay test results

## Multi-map integration regression

Command:

```sh
godot --headless --path . --script res://tests/multimap_integration_test.gd
tests/run_regression_suite.sh
```

Verified with Godot 4.7.2 after a headless editor import:

- Both map definitions load; Port Aster and Hatirjheel build their world data.
- The ASTER C100 moved 5.2 m in Port Aster and 6.2 m in Hatirjheel during the
  1.5-second test drive from each map's default start.
- Four consecutive runtime map switches passed, and a switch initiated from
  the paused map selector preserved the paused/resumable state.
- Isolated profile files retained different transforms, paint, time, weather,
  and settings. The live map registry still resolves Port Aster's legacy save
  path and the Hatirjheel-specific profile path.
- The mapped Modhubag Bridge received a 3.81 m inferred deck profile, and a
  physics ray hit its matching bridge-deck collider.
- One CNG auto-rickshaw, cycle rickshaw, and bus moved on direction-aware
  left-hand-lane offsets during the test.
- Hatirjheel attribution was visible in the HUD; it was hidden again after
  returning to Port Aster.
- Test profiles and the previous map-selection setting were restored/removed
  by the test.
- `tests/run_regression_suite.sh` passed all eight state, save, vehicle,
  road, map-integration, vegetation, and collision checks.

## Visual and driving coverage still open

Rendered captures are stored at
`artifacts/screenshots/urban_riding_port_aster.png` and
`artifacts/screenshots/urban_riding_hatirjheel_dhaka.png`. The Hatirjheel frame
is captured from the Banasree start and shows the lakefront road and visible
OSM credit, but still has sparse, low-detail streetscape and does not prove
Bangla glyph quality. One captured run measured 59.8 FPS average, 16.67 ms p95,
319 draw calls, and 1.12 ms physics at 1600x900. The headless
test does not verify nighttime lighting, monsoon appearance, bridge junction
continuity, prolonged high-speed bridge handling, traffic collision/signals,
pedestrian animation, water-taxi appearance, or GPU performance. The Port
Aster regression suite remains the existing baseline; rerun it together with
the integration test before landing.
