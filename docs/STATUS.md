# Development status

## Phase 0 · Foundations complete

- [x] Bootstrap Godot 4.7.2 in the existing repository with Git LFS and an MIT code license.
- [x] Add issue and PR templates, 16 roadmap issues, nine milestones, and labels.
- [x] Write the story bible, character sheets, 21-mission outline and technical design.
- [x] Pass [GitHub Actions](https://github.com/ZenithGames01/Redline---Car-exploring-and-racing-game/actions/runs/46560097827) on the starter project at `797366a`.

The hosted Linux job ran lint, a fresh Godot import and the starter-scene smoke test. The first build was a title screen. No gameplay bugs were observed on that build.

## Phase 1 · Driving Core in review

- [x] Launch the Test Track from the title and drive one fictional Blender-built coupe.
- [x] Run four raycast wheel contacts at 120 Hz with springs, dampers, anti-roll, camber, toe, surface grip, temperature and wear.
- [x] Exercise measured acceleration, terminal speed, braking, skidpad and extreme-input checks.
- [x] Add keyboard and analog controls, five cameras, per-wheel telemetry and driving options.
- [x] Make Third Person the default and add a dedicated key, controller shortcut, and pause selector.
- [x] Add six practice starts and test the actual Test Track, surface grip, jump, clutch and reverse.
- [x] Build a cockpit-lite interior and check it on a Linux virtual display.
- [x] Export and launch the Test Track on Linux and on a hosted Windows runner.
- [x] Implement a Linux constant-force adapter and test the command limits and watchdog.
- [ ] Playtest handling and controller vibration on physical hardware.
- [ ] Confirm wheel input, force direction, and disconnect behavior on supported hardware.

### Phase 1 playtest

`PATH="$PWD/.venv/bin:$PATH" bash tools/ci/check.sh` runs lint, Godot import, nine startup and input checks, nine measured driving checks, and twenty Test Track checks. Driving tests use the same car scene as the game on a controlled asphalt surface.

| Check | Result |
| --- | --- |
| 0–100 km/h | 5.79 s |
| Terminal speed | 250.43 km/h, up 0.39 km/h in the last 5 s |
| 100–0 km/h | 38.38 m |
| Skidpad | 0.874 g over 6 s, 1.12 m mean radius error |
| Extreme-input suspension and airborne run | All 1,440 physics steps finite |

The initial car lifted both inside wheels on the skidpad. Lowering the center of mass restored stable cornering. The track check measures grip on ten surfaces and drives the jump through takeoff and landing, reaching 4.25 m at the car origin. The Linux display check caught a clipped HUD line and a roof that cut across the cockpit view. Both were corrected. Windows and Linux startup checks exercised the exported Test Track headlessly.

The native adapter test runs `python3 tests/wheel_feedback_check.py build/wheel/redline-wheel-feedback` after building the adapter as described in [Wheel feedback](WHEEL_FEEDBACK.md). It uses monitor mode without input hardware and checks the signed force limit, explicit zero, malformed packet handling and the watchdog timeout.

Open items by impact:

1. The feel of steering, brake and recovery assists needs a hands-on drive.
2. Physical controller layout and rumble need validation. CI feeds keyboard and analog trigger events into the actual scene.
3. The Linux force-feedback adapter still needs an actual device test. Windows wheel feedback needs a platform backend. See [issue #18](https://github.com/ZenithGames01/Redline---Car-exploring-and-racing-game/issues/18).
4. Windows graphical play and the 1080p hardware performance target still need measurement.

## Phase 2 · Car and Parts Data in review

- [x] Add three fictional car definitions and forty parts across engine, suspension, drivetrain, brakes, tires, aero, and paint.
- [x] Validate fitment and dependencies. Calculate PI and class from the resolved specifications and dyno.
- [x] Connect a tunable, versioned build to the turntable preview and the same driving model used on the Test Track.
- [x] Verify that upgrades change the rendered car, dyno output, and acceleration.
- [x] Measure acceleration and braking with a stock build and a street or track kit per car.
- [x] Show what is fitted in the selected slot and confirm successful installs.
- [x] Verify Third Person framing on the airborne ramp and banked line.
- [ ] Playtest setup tradeoffs and competitive PI balance on longer routes.
- [ ] Produce individual production models and sound profiles in the later art and audio passes.

### Phase 2 playtest

`PATH="$PWD/.venv/bin:$PATH" bash tools/ci/check.sh` runs the existing driving tests and twenty garage checks. The garage checks resolved 119 compatible part and car pairs, rejected invalid dependencies, migrated a v1 save, loaded the selected build into the Test Track, and drove the stock and upgraded coupe.

| Ignition comparison | Stock | Upgraded |
| --- | ---: | ---: |
| Steady-state dyno with high-flow turbo and prerequisites | 212.9 kW | 388.6 kW |
| Performance index for the turbo build | 585 | 777 |
| 0–100 km/h with the turbo build, road sport tires and road ECU | 5.79 s | 4.50 s |

The balance run used road sport tires, the road ECU, and a brake kit on each car. Ignition also used the high-flow turbo and prerequisites, Finch used intake and exhaust upgrades, and Rook used forged internals and race cams.

| Car | Stock → built 0–100 km/h | Stock → built 100–0 km/h |
| --- | ---: | ---: |
| Ignition | 5.79 → 4.51 s | 38.38 → 35.85 m |
| Morrow Finch | 7.96 → 7.35 s | 38.35 → 34.49 m |
| Vela Rook | 5.28 → 4.57 s | 37.48 → 34.65 m |

The camera checks kept the car visible with a level horizon during the jump and across 960 qualifying banked-turn frames. These are scripted in-game drives. Physical controller feel still needs a playtest.

The first three cars use the same placeholder shell with distinct paint and physical specifications. Part visuals cover tires, wheels, paint, body, splitter and wing. Prices are shown for comparison and installs are free in the Part Lab. The garage saves local builds without requiring a player account.

### Next

1. Playtest the outside camera on jumps and banked turns with keyboard and controller.
2. Tune each drivetrain and revisit PI bands with more measured runs.
3. Continue Phase 2 review and prepare the three separate Blender models for Phase 3.
