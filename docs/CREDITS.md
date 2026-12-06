# Credits

REDLINE is a ZenithGames01 project. Source code and documentation are MIT licensed. Rights to original visual assets and audio are reserved by their authors unless a specific asset entry grants other terms.

| Item | Source | License |
| --- | --- | --- |
| Godot Engine and its bundled resources | [Godot Engine](https://godotengine.org/license/) | MIT for the engine. See the engine's third-party notices for bundled libraries and fonts. |

The public project uses original REDLINE models, textures, sounds and music. Record the source URL, author, license, local path and any edits for external assets. Confirm their provenance before including them in a redistributed build.

The Ignition prototype coupe and the procedural Test Track are original REDLINE assets created for this project. See the Blender source and generator in the repository.

Harbor City, Switchback Pass, the cargo gantry and the street lamp are original REDLINE assets. The Blender sources and procedural road and terrain generators are included in the repository.

The car loops, weather and driving effects, radio chime, and both music stems are original REDLINE audio. Build the WAV files with `python3 audio/synthesize.py`.

## Supplied Low Poly preview

The private preview uses selected scenery from the user-supplied city FBX, its 512 × 512 color atlas, and the forest HDRI. It also uses all 20 houses from `LowPoly_House_20_Pack_fbx.fbx` and selected street vehicles from `LowPoly_Cars_01_fbx.FBX`. Both new packs use the supplied 1024 × 1024 color atlas. Creator and redistribution license metadata were unavailable. The public repository contains the import scripts and the procedural style. See [World style pipeline](WORLD_STYLE.md).

The optional private style expansion uses twelve tree variants from the supplied Low Poly Tree Collection and the supplied track-car FBX and its compatible textures. Creator and redistribution license metadata were unavailable. The original High Poly harbor architecture ships in public builds.

The optional highway deck uses two pieces from the supplied COLLADA road pack and its Road Colorscheme atlas. The archive contains no redistribution terms. The imported pack is included in private previews.

## Supplied city geography

The three user-supplied GLB tiles are centered at 37.8014, −122.4194 (San Francisco), 22.2780, 114.1750 and 22.2630, 114.1840 (Hong Kong). Their source files identify glTF-Transform v4.4.2 as a processing tool. The source provider and redistribution terms are unconfirmed. Only private preview exports include the derived layouts. An export without these files uses original REDLINE districts.

The street materials, façades, window patterns, entrance details, roofs and district connections are original REDLINE work built around the map data.
