# Performance Notes

## Previous local reference run

The earlier rendering baseline was measured on the AMD Radeon integrated GPU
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

## Current gameplay-fix run

After adding road-excluded vegetation, grouped trunk colliders, and the vehicle
physics fixes, a fresh 1600x900 capture on the same display reported:

| Measure | Previous sample | Current sample |
| --- | ---: | ---: |
| Average frame rate | 59.7 FPS | 58.7 FPS |
| 95th-percentile frame time | 16.67 ms | 16.67 ms |
| Draw calls | 290 | 284 |
| Physics processing | 1.16 ms | 1.15 ms |

These are two single-run, 60 Hz-limited observations. They show no measurable
physics-cost increase in this capture; they do not establish performance across
districts, longer sessions, or other hardware.

## Optimization changes

- Road segments, lane markings, streetlights, signs, and vegetation use
  instanced rendering where practical.
- Tree trunk collision shapes are grouped under static chunk bodies rather
  than represented as full mesh collisions.
- Shadow casting is disabled on small instanced road details and decorative
  props; buildings and the main sun retain shadows.
- Capture mode starts at a fixed downtown position to make visual and
  performance comparisons repeatable.

## Suspension and cockpit follow-up

A 1600x900 GL Compatibility capture after the suspension damping coordinate
fix and added cockpit geometry measured 58.5 FPS average, 16.67 ms p95 frame
time, 296 draw calls, and 1.24 ms physics. The immediately prior sample measured
58.7 FPS, 16.67 ms p95, 284 draw calls, and 1.15 ms physics. This is a single
comparison; the 12-call and 0.09 ms differences are small but should be
rechecked over repeated runs and cockpit/third-person views.

A trial increasing downtown building density caused a large frame-time
regression in a side-street capture and was reverted. Dense-building
optimization remains open; do not reapply the trial without repeatable
multi-location measurements.

## Follow-up

Measure startup time and steady-state frame pacing separately, repeat runs in
Central Heights and the peripheral districts, and profile shadow passes before
increasing city geometry density.

## Multi-map captures

After integrating Hatirjheel, actual gameplay captures on the local AMD Radeon
integrated GPU (Godot 4.7.2, Mesa 26.3.2, GL Compatibility) reported:

| Map / capture | Resolution | Average FPS | p95 frame time | Draw calls | Physics |
| --- | ---: | ---: | ---: | ---: | ---: |
| Port Aster, downtown drive test | 3072x1728 | 60.0 | 16.67 ms | 443 | 1.57 ms |
| Hatirjheel, Banasree start | 1600x900 | 59.8 | 16.67 ms | 319 | 1.12 ms |

Each is one display-limited capture, at different resolutions and locations;
they are not a controlled comparison or a guarantee for other integrated
GPUs. A Hatirjheel capture near the denser city blocks reported 763 draw calls
and 18.06 ms p95, showing that chunk density and capture location materially
affect rendering cost. Repeat captures across districts and nighttime/rain
conditions before claiming a stable performance profile.
