# Technical design

## Runtime

| System | Boundary | Verification |
| --- | --- | --- |
| Driver input | Map keyboard, analog controller and wheel inputs to normalized throttle, braking, steering and shift requests. Store remaps and accessibility presets in user settings. | Replay the same input samples without a physical controller. Test focus and remaps with hardware before release. |
| Vehicle | A 120 Hz rigid body with four downward wheel contacts. Evaluate suspension, tire forces, drivetrain, braking and assists in that order. Ground material supplies grip and rolling resistance. | Measure 0–100 km/h, terminal speed, stop distance, skidpad g, and finite motion on jumps and under alternating full inputs. |
| Renderer | Interpolate poses. Keep wheel, cockpit, chase and photo cameras separate from simulation. HUD subscribes to telemetry. | Compare physics traces with and without a renderer. Profile frame times at 1080p. |
| Car assembly | Validate the car, installed part set and tune before deriving a stat snapshot. Physics, meshes, sound and dyno consume that snapshot. | Verify required parts, conflicts, bounds, LFS imports, PI changes and dyno parity. |
| Events | Use an event definition, ordered checkpoints, race state, scoring and explicit reward settlement. Store track IDs and versions on ghosts. | Cover skipped gates, wrong-way, reset, duplicate payouts, ghost replay and retry. |
| World | Partition Cinder Coast roads into connected segments and cells. Stream presentation around the driver and maintain simplified path data for traffic and the map. | Drive across cell boundaries, save exploration, fast travel, and check frame times. |
| Story and economy | Use mission state to unlock events and dialogue. Grant credits, reputation and tokens only on settled outcomes. Use ally flags and a final choice for scene variants. | Simulate expected income and test both endings and old saves. |

A fixed step helps keep results repeatable on matching builds. Use sampled ghost poses and explicitly version track, car and physics data. Cross-platform bit-for-bit rigid-body replay is outside the current design.

## Driving prototype

Start with a fictional front-engine rear-drive coupe around 1,240 kg with six forward gears. Use progressively saturating slip-ratio and slip-angle forces with a combined force limit at each contact. Use separate bump and rebound damping and clamp suspension forces at zero. Model load-sensitive grip, tire temperature and wear with bounded rates. Expose pressure, static camber, toe, spring and damper rates, brake bias, gearing, and differential behavior as configuration.

Test the initial targets on dry asphalt. Treat them as acceptance bands to refine after playtesting.

| Check | Prototype acceptance target |
| --- | --- |
| 0–100 km/h | 5–9 s |
| Terminal speed | 185–255 km/h |
| 100–0 km/h | 30–52 m |
| Skidpad | 0.72–1.12 g sustained |
| Stability | Finite transforms and velocities across extreme-input and off-ground runs |

Implement drivetrain behavior behind one torque interface so engine curves, turbo spool, supercharger and EV regen can share assembly rules. Steering is speed sensitive by default. TCS, ABS, stability control, steering assistance and gearbox options blend between useful presets and direct inputs. Start with gamepad rumble. Real wheel force feedback requires platform device validation and a backend decision.

## Data and saves

Give cars, parts, events, tracks, speakers and lines stable IDs. A car contains mass, layout, base parts, handling parameters, engine curve, art and sound references and a short backstory. Parts contain slot, category, tier, price, mass delta, modifiers, fit constraints, unlock, visual socket and sound fields. Resolve modifiers into a complete stat snapshot with supported units. Compute PI from normalized power-to-weight, achieved grip, braking and speed rather than part value or rarity.

Save as versioned JSON under `user://`. Validate inputs and migrate one schema version at a time. Write a temporary file, close it, and replace the target where supported. Keep a last valid backup. Save a stable completion ID with rewards in the same write so retries cannot duplicate a payment.

## Content and performance

| Milestone | Player path |
| --- | --- |
| Initially playable | Test Track and baseline coupe |
| Parts and art | Garage → dyno or Part Lab → Test Track with three cars and forty parts |
| World and events | Harbor City → mountain road → ten distinct events and local ghosts |
| Story and release | Play Ignition and Switchbacks, then complete the slice art, roster, audio, weather, accessibility and presentation targets for v0.1.0 |
| Full game | Salt Flats, Pine Valley, Highway Loop and the remaining acts, activities and roster |

Keep discovery and event counts in data so the slice and full map can be validated separately. The full regional planning inventory is 40 markers, 12 barn finds, 15 speed traps, 10 stunts, 8 photo spots and 6 drift zones. Space time rewards and paid upgrades around story progress rather than tying story access to repeat events.

Target 16.7 ms for 1080p at 60 FPS. Set initial p95 budgets of 8 ms CPU and 13 ms GPU, accounting for overlapping CPU and GPU work. Flag frames over 33 ms at streaming boundaries and track memory on a 30-minute AI race. Keep high-poly art, lights, wet reflections and distant traffic adjustable. Validate on a documented mid-range Windows and Linux setup before publishing performance claims.

Audio uses RPM and load telemetry for generated engine families, plus surface, weather and impact sources. Build adaptive score layers from original music or clearly marked placeholders. Mix music, engine, effects and voice independently. Support subtitles, color presets and camera motion options without changing the driving model.
