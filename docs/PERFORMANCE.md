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
