# Playtest

Record the commit, OS, CPU and GPU, resolution, quality preset, controller, difficulty, car, build and weather used. For each check, record the expected and observed behavior, timestamp, result and steps to reproduce.

- Start from a clean checkout or release archive. Verify the launch path and exit from the keyboard and controller where available.
- Drive the Test Track on keyboard and gamepad. Try full braking, a low-speed turn, a jump, reverse, a surface transition, and a reset. Compare telemetry with the automated drive tests.
- Retry an event, finish it, and verify rewards once. Deliberately skip a gate, drive backward, and reset. Try difficulty and assist settings.
- Swap a part at the garage. Compare physical behavior, dynamics and visual placement. Reload the save and verify the assembly and progression.
- Test subtitles, remapping, focus paths, camera motion, and HUD scale. Use at least one alternative color preset.
- Log frame time and check for hitches at known streaming boundaries. Run the AI soak when the event phase supports it.

Mark unavailable feature checks as unrun. Rank confirmed issues by player impact. Fix and retest up to the five highest-priority issues before moving to the next phase. Report when fewer than ten issues were found.

## Joined city map

The repeatable check enters free roam from the title screen, parks the player car at each new garage, toggles world style, drives the three connecting roads using throttle, opens both map scales and reloads discovery data. Run on either the supplied or original edition.

```sh
godot --headless --path game --disable-render-loop --fixed-fps 120 --script "$PWD/tests/city_map_checks.gd"
```

During the remake, probes found buried road surfaces on uneven terrain, a bridge crossing a building, and a bridge entry interfering with the Harbor circuit. Street triangles now follow the terrain triangles and the bridges meet clear streets. Third-person captures exposed a garage sign blocking the camera and steep urban road grades. The garage signs moved forward, and Port Meridian filters local height spikes before constructing the roadbed.
