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

## Verify a change

On Linux, from the checkout root:

```sh
python3 -m venv .venv
.venv/bin/pip install -r tools/ci/requirements.txt
PATH="$PWD/.venv/bin:$PATH" bash tools/ci/check.sh
```

CI runs the same check on pull requests and pushes to `main`. Tags matching `v*` also build downloadable Linux and Windows archives in GitHub Actions.

| Path | Contents |
| --- | --- |
| `game/` | Godot project |
| `art/blender/`, `art/exports/`, `art/textures/` | Sources, exchange assets, and textures |
| `audio/` | Sources for the original audio pipeline |
| `tools/`, `tests/` | Development scripts and automated checks |
| `docs/` | Designs, status, credits, and playtest instructions |

See [development status](docs/STATUS.md), [technical design](docs/TECHNICAL_DESIGN.md), and the [story bible](docs/story/BIBLE.md). Source code and documentation use the [MIT License](LICENSE). Art and audio have separate terms in [Credits](docs/CREDITS.md).
