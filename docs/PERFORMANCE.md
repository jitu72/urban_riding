# Performance Notes

## Local reference run

The current rendering baseline was measured on the AMD Radeon integrated GPU
in the development environment using Godot 4.7.2 and Mesa 26.3.2 with the GL
Compatibility renderer. The game ran at 1600x900.

Command:

```sh
godot --path . -- --start-driving --drive-test --capture
```

Capture mode warms the scene for 600 rendered frames and reports metrics from
the most recent 180 frame times:

| Measure | Result |
| --- | ---: |
| Average frame rate | 59.7 FPS |
| 95th-percentile frame time | 16.67 ms |
| Draw calls | 290 |
| Physics processing | 1.16 ms |

This is one local sample and appears limited by the display's 60 Hz refresh.
Repeat the benchmark across multiple runs and representative city districts
before drawing broader conclusions.

## Optimization changes

- Road segments, lane markings, streetlights, signs, and vegetation use
  instanced rendering where practical.
- Shadow casting is disabled on small instanced road details and decorative
  props; buildings and the main sun retain shadows.
- Capture mode starts at a fixed downtown position to make visual and
  performance comparisons repeatable.

A trial increasing downtown building density caused a large frame-time
regression in a side-street capture and was reverted. Dense-building
optimization remains open; do not reapply the trial without repeatable
multi-location measurements.

## Follow-up

Measure startup time and steady-state frame pacing separately, repeat runs in
Central Heights and the peripheral districts, and profile shadow passes before
increasing city geometry density.
