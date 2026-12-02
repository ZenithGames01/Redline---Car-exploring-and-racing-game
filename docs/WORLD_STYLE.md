# World style pipeline

Open **Settings → Display → World style** in the title or pause menu. **Standard** uses the original scenery. **Low Poly** sets the alternate road, terrain and sky colors. The optional scenery pack adds Harbor City facades, forest trees, industrial structures, benches, fences and crates. The optional residential and car packs add 20 houses in Harbor City, models for traffic and parked cars, and an alternate exterior for each of the four playable cars. The playable exteriors use the supplied colors, and their wheels turn and spin on the original suspension. The Test Track uses the same preference for its cars, tarmac and verge props.

The pack uses an explicit selection of ten FBX meshes. Each is placed by its ground pivot and fit to its intended world footprint. The existing world and tire collision stay in place. Trees use the same streamed detail cells as the original vegetation, with one instanced batch per cell. The Pine Valley sky blends the forest panorama near the horizon in daylight.

## Build the optional scenery, house, and car packs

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

The scenery importer exports ten named meshes with the 512 × 512 JPG atlas and converts the panorama to a ZIP-compressed 16-bit OpenEXR.

Extract the two residential and car texture archives. Both FBX files reference `textures/color_1024x1024.jpg`. Pass each FBX with its atlas to export `houses.glb` and `street_vehicles.glb`.

```sh
blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
  --python tools/blender/import_street_packs.py -- \
  /path/to/LowPoly_Cars_01_fbx.FBX \
  /path/to/car-textures/textures/color_1024x1024.jpg \
  /path/to/LowPoly_House_20_Pack_fbx.fbx \
  /path/to/house-textures/textures/color_1024x1024.jpg \
  game/assets/low_poly_supplied
godot --headless --path game --editor --import
```

The game reads the optional packs on scene entry and switches between visuals when you change the style. The same collision shapes are used in both styles within a build.

The private preview archives include these files. Keep the supplied and converted files local until their redistribution terms are known. Public source builds use the procedural Low Poly palette and original vehicles.
