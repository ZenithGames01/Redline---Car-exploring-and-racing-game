# World style pipeline

**Low Poly** is the default world style. Open **Settings → Display → World style** in the title or pause menu to switch to **Standard**, which uses the original scenery. Saved style choices persist, and **Restore defaults** selects Low Poly.

Low Poly sets the road, terrain and sky colors across Cinder Coast and the Test Track. The optional scenery pack adds Harbor City facades, forest trees, industrial structures, benches, fences and crates. The optional residential and car packs add 20 houses, traffic and parked vehicles, and four playable exteriors with colors from the supplied atlas. The Vela Lark and Morrow Strata use their original Blender bodies and support garage paint options. All cars use the same suspension in either style.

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

## High Poly and the tree collection

**Settings → Display → World style → High Poly** turns on a Harbor City art pass with multi-pane windows, stone and metal surfaces, rooftop equipment, covered entrances, and lit windows after dusk. It uses the existing roads and building collision. **Low Poly** is the default and uses the optional tree collection in the mountains and Pine Valley.

The private preview uses one supplied detailed track-car exterior for the **Morrow Strata** in High Poly. The car keeps its original handling, and the supplied wheels and brake meshes follow the existing suspension. The original paintable body appears with custom paint or lightweight body panels and at longer distances. Other cars retain their original bodies.

To rebuild the private packs, extract the tree and car textures and pass them with the source models to Blender.

```sh
blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
  --python tools/blender/import_style_expansion.py -- \
  /path/to/LowPoly_Tree_Collection_01_fbx.FBX \
  /path/to/textures/color_1024x1024.jpg \
  "/path/to/source/McLaren P1 GTR 2015.fbx" \
  /path/to/car/textures \
  game/assets/low_poly_supplied game/assets/high_poly_supplied
godot --headless --path game --editor --import
```

The exporter selects twelve upright trees and the complete track-car exterior, including separate wheels and brakes. The detailed Harbor buildings are original REDLINE geometry and shaders.
