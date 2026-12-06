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

`PATH="$PWD/.venv/bin:$PATH" bash tools/ci/check.sh` runs lint, Godot import, eleven startup and input checks, nine measured driving checks, and twenty-two Test Track checks. Driving tests use the same car scene as the game on a controlled asphalt surface.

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
The initial sound profiles remain planned for the audio pass.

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

Part visuals cover tires, wheels, paint, body, splitter and wing. Prices are shown for comparison and installs are free in the Part Lab. The garage saves local builds without requiring a player account.

## Phase 3 · Modular car art complete

- [x] Create separate Blender models for the Ignition coupe, Morrow Finch hatchback and Vela Rook rally sedan.
- [x] Export three shell detail levels, editable aero sockets and separate chassis, wheel and brake hardware.
- [x] Import four swappable aero meshes. Attach them at the corresponding mounts and retain their position across detail changes on each car.
- [x] Add a garage view that turns toward the selected slot and animates a wing or splitter as it seats.
- [x] Verify the Blender exports and Godot imports with automated scale, triangle count, socket and LOD checks.
- [x] Bake ambient occlusion into all nine shell exports. Preserve the shading when aftermarket paint is installed.
- [x] Use authored convex hulls, spinning wheels and steerable brake mounts in the garage and on the Test Track.
- [x] Verify live wall contact, wheel and brake motion, and the driving baseline with the new art.

### Phase 3 playtest

| Shell | LOD0 triangles | LOD1 triangles | LOD2 triangles |
| --- | ---: | ---: | ---: |
| Ignition | 3,410 | 1,564 | 668 |
| Morrow Finch | 3,294 | 1,546 | 668 |
| Vela Rook | 3,654 | 1,612 | 668 |

All four aero pieces are between 108 and 540 triangles. The shell switches at 32 m and 66 m. Wing, splitter and wheel variants stay centered at their original attachment points. Each wheel follows the raycast suspension, while its caliper steers with the hub without spinning.

The first bake hit a decimation issue that left dark corners on the distant shells. The generator now simplifies geometry before baking. The stock Ignition still reached 100 km/h in 5.79 s and stopped in 38.38 m after the convex collision swap. The jump and banked-turn camera checks and all three wall impact tests passed. See [Art pipeline](ART_PIPELINE.md).

## Phase 4 · Cinder Coast first route

- [x] Open a connected Harbor City street grid, docks, tunnel and mountain road in free roam.
- [x] Carry the active garage build into Cinder Coast with Third Person as the default.
- [x] Add three garage stops, including two mountain pull-offs, and two roadside markers.
- [x] Reveal the map as the player drives. Save discoveries and enable fast travel to visited garages.
- [x] Cycle daylight and turn on headlamps and streetlights at night.
- [x] Add four traffic vehicles with varied speeds, lane following, obstacle braking and physical contact.
- [x] Stream local street and hillside detail by 128 m cells.
- [ ] Profile transitions and night lighting on target hardware. Road collision, terrain and skyline stay resident in this first route.

### Phase 4 playtest

The scripted route starts at the title and drives continuously from Harbor Garage to Signal Point with ordinary throttle and steering. It reaches 135.3 m elevation and visits all five discovery sites, including both markers. It also scans asphalt support across all three lane positions, slows a traffic car for an obstacle, checks the day/night cycle, fast travels in both directions, and reloads the saved map. A separate step drives the selected Rook out of Garage / Part Lab with its wing attached.

For the visual pass, the Linux renderer was exercised at 1280×720 on a software virtual display. This verifies scene presentation. Performance on a mid-range gaming PC and physical controller play still need hardware.

### Next

1. Playtest the new route and profile chunk transitions at target resolution.
2. Expand the region around the first two districts as campaign content needs it.


## Phase 5 · Events and AI playable

- [x] Add ten closed-course events across sprints, two-lap circuits, mountain time attacks and drift.
- [x] Run ordered, directional checkpoints, lap counts, wrong-way cues, quick restarts, and results.
- [x] Apply a rear handbrake and score forward, grounded drifts using speed, angle, route proximity and a chain multiplier.
- [x] Show medals and save records per car. Replay best solo times as ghosts.
- [x] Give Quay Runner four pace settings, corner-aware braking, lane changes around the player, and a wider line with a brief pace loss at lower settings.
- [x] Award credits and reputation for the first medal and each improvement.

### Phase 5 playtest

The scripted Rook finished all ten events through normal driving inputs. It completed both laps of Quay Loop in 66.358 s, Dock Loop in 66.017 s, and Harbor Grand Loop in 136.858 s. Handbrake turns earned 73 points on Ridge Drift and 46 on Signal Drift. Separate scoring checks verify the chain multiplier and expiration. The Hill Climb ghost stores ten samples per second and keeps the earlier replay when a new run is slower.

Quay Runner is a non-colliding waypoint opponent with a planned finish pace. It adjusts its line to leave room during passes. Drift medal balance, controller feel, and a long rival soak test remain open.

## Phase 6 · Ignition and Switchbacks playable

- [x] Open the story at the garage with the Prototype model, a camera cut, a driver profile and a starter brake service.
- [x] Race Inez through the tunnel and docks to earn the Harbor permit, then climb to Signal Point.
- [x] Find two of Ada’s recordings and read them again in the lap notes.
- [x] Compare setups with Kenji. An offered tire loan or longer qualifying gap changes preparation for the mountain races.
- [x] Add a fog time attack and finish the lead-and-chase finale with slipstream and gap scoring.
- [x] Save credits, reputation, race preparation, ally choice, lap notes and progress. Offer a wider qualifying margin after two unsuccessful attempts.

### Phase 6 playtest

Run `PATH="$PWD/.venv/bin:$PATH" bash tools/ci/check.sh`. The campaign test starts from a clean profile at the title and drives all nine story heats. It checks both note proximity triggers, fog restoration, the pace-notes branch, race rewards, the optional tire purchase, and save reload after filing Ada’s schedule. The same command checks the free-roam event roster and the earlier driving, garage, and world systems.

Dialogue uses on-screen text with structured speaker, emotion, and trigger fields. The opening economy covers campaign race preparation. The full shop, garage tiers and recorded performances are outside this increment.

### Next

1. Playtest drift medal thresholds, Kenji’s close-following behavior and controller navigation on hardware.
2. Profile the region and add the Phase 7 audio, weather and accessibility passes.

## Phase 7 · Vertical slice polish

- [x] Add original layered engine audio, driving and weather effects, an adaptive score, and a five-channel mixer.
- [x] Add dynamic clear, rain, and fog in free roam, plus snow at elevation. Wet and snowy surfaces affect tire grip.
- [x] Add a paused free-camera photo mode with focus, filters, time and weather previews, and PNG export.
- [x] Persist graphics quality, HUD scale, minimal readouts, checkpoint palettes, subtitle settings, reduced camera motion, and remappable keyboard controls.
- [x] Guide the player through throttle, steering, braking, camera switching, and a practice station. The guide is skippable and replayable.
- [x] Batch Cinder Coast scenery by cell; keep the same collision, positions, and terrain. Keep the fog mission’s weather on retry.
- [x] Run the rival driver for 30 simulated minutes, including 15 race starts and finishes with zero node growth.
- [x] Measure the 1080p cloud renderer and package the Windows and Linux vertical slice for v0.1.0.
- [ ] Playtest physical wheel feel, tune drift medals, and measure the 1080p target on a mid-range GPU.

The release contains three cars, two story acts, and ten events. Rina’s radio cue and text dialogue ship with the slice. The next regions and additional vehicles follow in Phase 8. See the [release notes](RELEASE_NOTES.md) and [performance report](PERFORMANCE.md).

## Phase 8 · Inland expansion and campaign finale

- [x] Add a continuous drive from Signal Point into Salt Flats, Pine Valley, and Old Highway Loop.
- [x] Add three garages and two landmarks to discovery, map reveal, and fast travel.
- [x] Add five events with speed-trap timing, a quarter-mile drag, recorder delivery, a wet rally, and three-lap endurance.
- [x] Extend the v0.1.0 story save through Act 3’s telemetry investigation, Act 4’s relay, and Act 5’s final race and closing drive.
- [x] Add an ally choice in each inland act, two preparation routes, and workshop or Prototype endings.
- [x] Add the Aster Vesper roadster, its Blender source and three LODs, a distinct engine mix, and two parts for rally and endurance.
- [x] Add the local Daily Challenge rotation and a three-event Redline Rush with one payout for the chain.
- [ ] Extend the roster toward 40. Precision and efficiency activities continue in Phase 10.
- [ ] Balance the expanded catalog, tune event targets on physical hardware, and profile the larger world on a mid-range GPU.

The shipped v0.1.0 tag remains on the original desktop slice. A completed release save opens Act 3’s briefing with the garage, records and notes intact. This expansion uses the existing versioned save and adds independent slots for the inland story choices.

### Phase 8 playtest

`PATH="$PWD/.venv/bin:$PATH" bash tools/ci/check.sh` covers the original two acts, the continuous summit-to-depot drive, new discoveries, a road-surface scan, the new event types, and the story from a completed v0.1.0 profile through the finale. Both closing choices have distinct dialogue and a saved ending. The artistic validation measures Vesper’s shell at 3,262, 1,518 and 644 triangles from nearest to farthest LOD.

## Phase 9 · Alternate scenery style and release preparation

- [x] Add a persistent, live Standard / Low Poly choice in Display settings.
- [x] Import ten non-residential scenery meshes, the color atlas, and the forest HDRI into the supplied-model preview.
- [x] Use the scenery in Harbor City, the docks, Salt Flats, Pine Valley, and the Test Track. Match the alternate meshes to the existing world geometry.
- [x] Verify mode changes during a paused drive with weather, camera, collision, and event state in place.
- [ ] Confirm redistribution provenance for the supplied scenery before adding those files to the public repository.
- [ ] Continue expansion and device playtesting before assembling a wider release candidate.

The city scenery export uses the supplied skyline, trees, and props. Windows and Linux preview builds carry the supplied scenery. Source builds use a procedural palette if the optional pack is absent.


## Phase 10 · Precision and efficiency events

- [x] Add Quay Slalom with eight alternating gates and timed medals.
- [x] Add Dockside Parking with an approach, an outlined bay, centering and alignment scoring, and a 1.5-second stop.
- [x] Add Salt Flats Eco Run with a 65 km/h limit, a 43-second allowance, and penalties for energy use, speeding, leaving the tarmac, and overtime.
- [x] Add all three to Coast Events, and save scored personal bests per car.
- [x] Drive the three challenges in Standard and Low Poly and test the scored results.
- [ ] Tune medal thresholds across vehicles with a hands-on playtest.

The scripted Ignition crossed all eight slalom gates in 17.52 seconds, scored 97 in Dockside Parking, and scored 100 in the Eco Run in 30.7 seconds. The eco score uses throttle, simulated engine load, speed and time. It represents challenge points for REDLINE. Run `PATH="$PWD/.venv/bin:$PATH" bash tools/ci/check.sh` to exercise the expanded event roster and both world styles.

The supplied-model preview also uses all 20 houses from the residential pack in Harbor City and cars from the vehicle pack for all four playable exteriors, moving traffic, and parked vehicles. The style checks cover the house placements, steering and wheel animation, and live style switching with the original car collision.

## Phase 11 · Low Poly baseline and roster expansion

- [x] Default to Low Poly on fresh profiles and when restoring defaults. Honor saved preferences.
- [x] Add the Vela Lark AWD gravel wagon and Morrow Strata RWD grand tourer to Garage / Part Lab and every drive mode.
- [x] Author Blender bodies with three LODs, paintable panels, aero sockets, wheel hardware and separate chassis hulls.
- [x] Give each car its own engine loops, then verify the garage-to-track flow, compatible parts, and braking and acceleration.
- [ ] Continue toward the larger roster and validate handling on physical hardware.

The Lark has more suspension travel and grip on loose surfaces. The Strata has a supercharged engine and a longer final drive for paved routes. The new shells weigh in at 3,818 and 3,726 triangles at their closest LOD. Photorealistic presentation is planned separately.

## Phase 12 · Cars and progression

- [x] Add the Sable Kite turbo sport compact, with Blender source, three LODs, modular aero, and dedicated engine audio.
- [x] Add three reputation rewards in Part Lab. Event medals and campaign progress unlock two paints and a mixed-surface tire.
- [x] Keep custom paints visible in Low Poly by showing the car's original paintable body when a paint is equipped.
- [ ] Continue toward the long-term goal of 40 cars. The release candidate contains seven cars and 45 parts.

## Phase 13 · Balance and polish

- [x] Recalibrate the three precision events using scripted driving baselines.
- [x] Add a browser start screen and direct PNG downloads from Photo Mode.
- [ ] Measure hardware force feedback and frame times on representative devices.

## Phase 14 · Low Poly 0.2.0 release candidate

- [x] Keep Low Poly as the default and retain the existing save schemas.
- [x] Add reproducible macOS universal, single-threaded Web exports, and a Chrome-installable offline app for ChromeOS.
- [x] Keep the user-supplied packs in private builds. The public web export uses REDLINE's original assets.
- [ ] Obtain Apple notarization for public macOS distribution and playtest the installed web app on Chromebook hardware.

See [installation and web hosting](INSTALL.md).

## Phase 15 · High Poly preview

- [x] Keep Low Poly as the default and expose High Poly in Display settings.
- [x] Add twelve textured tree variants to the Low Poly mountains and Pine Valley.
- [x] Add a High Poly art pass to 24 Harbor City buildings on the existing streets.
- [x] Integrate the supplied detailed track car as the Strata's High Poly exterior in private builds.
- [x] Add seven original High Poly exteriors and three connected districts in the city remake.
- [ ] Continue toward photorealistic environment art, materials, and lighting.

The first High Poly preview used an original Harbor City art pass. The later city remake uses three uploaded map tiles. The Bugatti FBX contained no geometry. The Corvette model and textures, Porsche archive, and 10-Car FBX exceeded the workspace transfer limit.

### High Poly vehicle and world refinement

- [x] Add original detailed exteriors and wheel hardware for all seven garage cars.
- [x] Add reflective studio lighting, changing cloud cover and weather-responsive asphalt.
- [x] Remove overlapping Old Highway Loop corner surfaces, add missing lane markings, and guard the deck edges while keeping the approach open.
- [x] Ground Pine Valley trees against the rendered terrain and keep the Low Poly variants batched.
- [x] Preserve the fitted wheel and body visuals and the visible hood in cockpit view.
- [ ] Continue bespoke cockpit art and photorealistic world materials across the full map.


## Connected city map remake

Free roam opens in North Beach Quarter. Three road crossings link the original campaign coast, North Beach Quarter, Port Meridian and Lantern Ridge. Each new district has a discoverable garage. Both world styles share driving geometry, and the region map preserves player discoveries from earlier saves.

The supplied build uses 13,387 source-derived building outlines and 2,730 mapped tree positions. The public edition generates original districts. Interior modelling, new city traffic routes and an on-device Chromebook benchmark remain open.
