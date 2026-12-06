# REDLINE

*Every road remembers who ran it.*

REDLINE is a desktop driving game about restoring a garage, building fictional cars, and racing across Cinder Coast to find out what happened to the region's best mechanic. Development starts on a closed test track before expanding into the open world.

## Run locally

Install [Godot 4.7.2 Standard](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) and [Git LFS](https://git-lfs.com/). Blender 4.3 is the starting tool for authoring assets.

```sh
git lfs install --local
git lfs pull
godot --path game --editor
```

Press **F6** to run the open scene or **F5** to run the project. You can also run the main scene directly with `godot --path game`. On Windows, import `game/project.godot` through the Godot project manager.

## Explore Cinder Coast

Choose **Explore Cinder Coast** on the title screen or in **Garage / Part Lab** to start on a street in **North Beach Quarter**. Follow the bridges to **Port Meridian** and **Lantern Ridge**. The breakwater crossing connects the new districts to the original Harbor Garage, mountain pass and race routes. The story still starts at the inherited garage.

Press **M** or **Back / View** for the street map. Choose **Region map** to see the district connections. Street lines brighten as you explore. Select a discovered garage to fast travel, or press **T** to reset at your last garage. Discovery and explored map cells save separately from your car build. From the command line, use `-- --cinder-coast` to launch free roam.

## Play the story

Choose **Start Story** on the title screen. Fit the starter pads with Dex, race for the garage permit in **Ignition**, then head to the pass in **Switchbacks**. Once Kenji hands over Ada’s schedule, the story continues into the Salt Flats workshop, Pine Valley, and the Old Highway finale. During the campaign, press **K** or **D-pad Right** to open your briefing, read collected lap notes, or buy optional race preparation. Finishing missions and improving event medals earns credits and reputation. Your next mission, notes, and upgrades save automatically.

Use **Continue Story** on the title screen to pick up where you left off, or use `-- --story` to open it directly.

## Race in Cinder Coast

In free roam, press **J** or **D-pad Up** to choose from eighteen closed-course events. Sprints and two-lap circuits have a rival with four pace settings. Switchback Hill Climb and Switchback Descent can replay your own fastest run as a ghost. Drift routes score speed and angle while the car slides forward along the marked road. The inland expansion adds a speed trap, a drag strip, a muddy rally, a recorder delivery, and a three-lap endurance race.

Wait for **GO**, then cross the highlighted checkpoints in order. Tap **Space** or **A / Cross** to apply the rear handbrake. Results track time or drift points, medals, and personal bests for the current car. Press **T** or click the **left stick** during a run to restart. The pause menu also lets you leave an event and reopen the roads to traffic.

**Quay Slalom** times eight alternating gates. **Dockside Parking** scores how closely you center the car in the bay after a 1.5-second stop. **Salt Flats Eco Run** scores a combination of gentle throttle, staying on the tarmac under 65 km/h, and finishing within the time allowance.

Choose **Redline Rush** to link Tunnel Dash, Survey Speed Trap, and Relay Delivery. Earn a medal in each to keep going and collect a reward at the end. The **Daily Challenge** selects a new course at midnight UTC using a local rotation. It needs no account or network connection.

Use `-- --coast-events` to open the event menu directly.

## Drive the Test Track

Select **Drive the Test Track** to start in Third Person behind the car. The acceleration lane, skidpad and slalom, banked turn, jump, and surface road are marked with trackside signs.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Throttle, brake | W / S or ↑ / ↓ | Right / left trigger |
| Handbrake | Space | A / Cross |
| Steer | A / D or ← / → | Left stick |
| Reverse | R | B / Circle |
| Shift down, up | Q / E | Left / right shoulder |
| Clutch in manual | X | X / Square |
| Cycle camera views | C | Y / Triangle |
| Return to Third Person | V | Right stick click |
| Reset on grid | T | Left stick click |
| Tire telemetry | F2 | Back / View |
| Pause and driving assists | Esc | Start / Menu |

The car starts with automatic shifting. Press **Esc** or **Start** to choose a practice station or change the assists. **Reset** returns to the selected station. Hold the clutch while shifting in manual mode. Controller vibration can be turned off in the pause menu.

Run `godot --path game -- --test-track` to start directly on the track. The same `-- --test-track` option works with the exported game. Physical steering-wheel force feedback has an [experimental Linux adapter](docs/WHEEL_FEEDBACK.md).

## Photo mode and settings

Press **P** or **D-pad Left** while driving to freeze the scene. Use **WASD** and **Q/E** to move, and hold the right mouse button to look around. On a gamepad, look with the right stick and hold **RB / R1** to move with the left stick and triggers. Adjust the lens, focus, blur, color, weather, and time of day, then choose **Save PNG** or **Open photo folder**.

REDLINE starts in **Low Poly** on a fresh profile. Switch styles any time in **Settings → Display → World style**. **High Poly** adds detailed factory car meshes, showroom reflections, weather-responsive asphalt, and the Harbor City architecture pass. The private preview also includes a supplied stock Strata exterior. The supplied-model preview includes four alternate car bodies, traffic and parked vehicles, 20 Harbor City houses, skyline buildings, industrial structures, street props, and twelve new tree variants. The setting saves automatically and takes effect during a paused drive.

Open **Settings** from the title or pause menu for five mixer channels, graphics presets, free-roam weather, key remapping, and accessibility controls. One-handed driving uses the arrow keys, **Shift** for the handbrake, and **Shift + Down** for reverse. Start the Test Track for the driving guide, or replay it from the pause menu.

## Build a car

Open **Garage / Part Lab** from the title or pause menu. The seven-car roster includes the Vela Lark AWD gravel wagon, Morrow Strata RWD grand tourer, and Sable Kite turbo sport compact. Choose a car, pick a part slot, and press **Apply selected part** to fit an upgrade. The garage lists any required parts. Installs are free in Part Lab. Earn reputation to unlock two paints and the Quay mixed-surface tires.

Each car has its own body, wheels, chassis hull and engine mix. Selecting an aero slot turns the car on the stand, and the wing or splitter animates into place when fitted. Compare the dyno curves and performance index with the factory values as you adjust tuning. **Drive this build** sends the selected setup to the Test Track in Third Person. Each car's setup is stored in `user://garage.json`. Use `-- --garage` to open the garage directly.

## Install or host a build

The release candidate supports Windows, Linux, macOS, ChromeOS through a web app that installs from Chrome and plays offline, and browser play. See [installation and web hosting](docs/INSTALL.md).

## Verify a change

On Linux, from the checkout root:

```sh
python3 -m venv .venv
.venv/bin/pip install -r tools/ci/requirements.txt
PATH="$PWD/.venv/bin:$PATH" bash tools/ci/check.sh
```

GitHub Actions runs the same checks, builds Linux and Windows archives, and launches the exported story and event entry points. Find the downloads on the workflow run page.

| Path | Contents |
| --- | --- |
| `game/` | Godot project |
| `art/blender/`, `art/exports/`, `art/textures/` | Sources, exchange assets, and textures |
| `audio/` | Sources for the original audio pipeline |
| `tools/`, `tests/` | Development scripts and automated checks |
| `docs/` | Designs, status, credits, and playtest instructions |

See [development status](docs/STATUS.md), [technical design](docs/TECHNICAL_DESIGN.md), and the [story bible](docs/story/BIBLE.md). Source code and documentation use the [MIT License](LICENSE). Art and audio have separate terms in [Credits](docs/CREDITS.md).
