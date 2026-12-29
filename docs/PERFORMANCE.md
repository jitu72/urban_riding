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

## Waterfront Ferris wheel (2026-12-29)

`tests/ferris_wheel_test.gd` compares 60-frame rendered samples with the wheel
hidden and visible from a road viewpoint on each map at 1600x900 (AMD Radeon
integrated GPU, Godot 4.7.2, Mesa 26.3.2 GL Compatibility):

| Map | Draw calls hidden → visible | ms/frame with wheel |
| --- | ---: | ---: |
| Port Aster | 877 → 890 | 16.64 |
| Hatirjheel, Dhaka | 311 → 324 | 16.65 |
| Liberty City | 306 → 319 | 16.92 |
| Tideway Keys | 306 → 319 | 16.67 |

The wheel adds 13 draw calls (seven MultiMesh batches, hub, two non-shadowing
night omni lights, plus shadow passes) and no measurable frame-time increase on
this 60 Hz-limited display. Seven `MultiMesh` batches share one
`StandardMaterial3D` plus one unshaded LED shader; fine truss/railing detail
culls past 300 m while main structure stays visible at distance. These are
single-location samples, not a guarantee across all hardware or views.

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

## Four-map measurements • 2026-12-29

HP EliteBook 845 G8, Ryzen 5 PRO 5650U, 16 GB, AMD Radeon integrated
graphics, Fedora, Mesa 26.3.2 OpenGL Compatibility and Godot 4.7.2.
These are desktop gameplay observations. Other QA windows shared the GPU
for part of the runs. They are unsuitable for comparing map complexity.

The Tideway endurance run recorded 58.27 rendered FPS at 1600×900 over
310.26 seconds, approximately 4.96 km across 24 different 200 m cells.
It ran before the shared-generator refactor. The endurance harness counts
18,000 physics ticks above 1 m/s, with repeated starts and steering changes.
Distance integrates vehicle speed and excludes spawn jumps.

Final GPU cycle-end Godot static allocation samples were 110.19, 93.64,
93.64, 93.70 and 92.68 MB. The first four visits ended with 1,031 nodes.
The final start was in a different district with 908 nodes. This sample
showed no sustained increase. It does not measure all GPU or process memory.

Low disables sun shadows and limits the camera to 450 m. Medium keeps
145 m shadows, High extends them to 220 m, and Custom exposes shadow and
view-distance switches. Test 1080p with the desired preset on an idle
desktop before making a frame-rate commitment.

The completed Liberty run used a compact 640×360 window after two
interrupted desktop runs. It recorded 57.40 rendered FPS over 319.03 s,
approximately 4.79 km and 15 cells. Both completed endurance runs exceeded
five minutes of moving time. No 1080p FPS estimate is extrapolated.
