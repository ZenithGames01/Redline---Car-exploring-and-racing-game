# World style pipeline

Open **Settings → Display → World style** in the title or pause menu. **Standard** uses the original scenery. **Low Poly** sets the alternate road, terrain and sky colors. With the supplied-model pack installed, it also swaps Harbor City facades and forest trees and brings in industrial structures, benches, fences and crates. The Test Track uses the same preference for its tarmac and verge props.

The pack uses an explicit selection of ten FBX meshes. Each is placed by its ground pivot and fit to its intended world footprint. The existing world and tire collision stay in place. Trees use the same streamed detail cells as the original vegetation, with one instanced batch per cell. The Pine Valley sky blends the forest panorama near the horizon in daylight.

## Build the optional scenery pack

Extract the three source archives locally. Pass the FBX, the supplied 512 × 512 JPG, and the forest EXR to the Blender importer.

```sh
blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
  --python tools/blender/import_city_style.py -- \
  /path/to/LowPoly_City_01Ready.fbx \
  /path/to/color_512x512.jpg \
  /path/to/forest.exr \
  game/assets/low_poly_supplied
godot --headless --path game --editor --import
```

The importer exports ten named meshes with the shared JPG atlas and converts the panorama to a ZIP-compressed, 16-bit OpenEXR supported by Godot. The game reads those files on scene entry. Changing the style only updates visuals in the loaded scene.

The preview archives provided to the user who supplied the files include these files. Keep the supplied and converted files local until their redistribution terms are known. Public source builds can still select Low Poly and use the procedural palette.
