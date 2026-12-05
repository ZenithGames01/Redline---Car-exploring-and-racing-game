# REDLINE performance

At 1080p, the target is a 16.67 ms frame, with 5 ms for CPU work and 11 ms for GPU rendering. Investigate recurring frames above 33.3 ms and repeatable hitches above 50 ms. Enable the performance overlay in **Settings → Display** to see frame time, process time, physics time, draw calls, and rendered objects.

## Profiling

From the repo root, run the renderer and the rival soak:

```sh
godot --path game --resolution 1920x1080 --fullscreen --script "$PWD/tools/performance/frame_times.gd"
godot --headless --path game --disable-render-loop --fixed-fps 120 \
  --script "$PWD/tools/performance/rival_soak.gd"
```

The graphics script records 60 rendered frames per location after warm-up. Software OpenGL readings on the cloud VM measure the full rendering path on the CPU. A hardware GPU benchmark is needed to validate the target. The rival soak steps the same waypoint driver at 120 Hz for 30 simulated minutes across six tracks and four pace settings. All 15 races finished with zero node growth after cleanup.

## 1080p cloud measurements

Measured at 1920×1080, Balanced, on five vCPUs of an Intel Xeon Platinum 8573C with Mesa 25.0.7 llvmpipe and the Godot Compatibility renderer. The three samples were taken after loading each location. They are software-rendering measurements.

| Location | Draw calls before batching | Draw calls after batching | After p50 | After p95 | After p99 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Harbor, clear | 1,312 | 691 | 330.4 ms | 448.0 ms | 510.0 ms |
| Docks, rain | 797 | 506 | 257.1 ms | 329.6 ms | 371.5 ms |
| Switchback Pass, fog | 1,735 | 355 | 208.8 ms | 271.3 ms | 317.8 ms |

Batching reduced the number of draw calls by 37–80 percent. It did not improve median times on this software renderer. The Performance preset uses 70% resolution for the 3D scene and shortens shadow and detail ranges. This hardware needs a separate pass before claiming 60 FPS.

## Three-district map

The close-range streets and façades stream in 128 m cells. Distant building faces use shared materials. Original tree models use area-batched instances. Run this from the repository root to sample each district garage in third person. Append `--high-poly` to repeat the same drive-camera setup with the High Poly style.

```sh
godot --path game --rendering-method gl_compatibility --resolution 960x540 \
  --script "$PWD/tools/performance/frame_times.gd" -- --districts --performance
```

| District | Low Poly draws | Low Poly p50 / p95 (ms) | High Poly draws | High Poly p50 / p95 (ms) |
| --- | ---: | ---: | ---: | ---: |
| North Beach Quarter | 709 | 145 / 223 | 1,036 | 143 / 193 |
| Port Meridian | 566 | 113 / 207 | 893 | 85 / 116 |
| Lantern Ridge | 171 | 62 / 99 | 221 | 57 / 82 |

Each measurement used 30 warm-up frames and 60 captured frames with the supplied street map on Godot 4.7.2, the Performance quality setting, and Mesa llvmpipe. Other validation processes shared the cloud CPU during these runs. All six p50 results exceed the 16.67 ms frame target. Hardware Chromebook and mid-range desktop frame times remain unmeasured.
