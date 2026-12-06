# Art pipeline

In Blender, work in meters with Z up and −Y forward. The car root sits on the ground at the vehicle center. Export GLB with Blender's standard Y-up conversion. That gives a car facing +Z in Godot. Rotate the imported art root by 180° around Y once so runtime cars face Godot's −Z. The physics rig uses the imported hull and sets wheel poses at runtime.

| Object | Naming |
| --- | --- |
| Shell | `car_<id>_body` |
| Wheel | `car_<id>_wheel_FL`, with FR, RL, RR for the other corners |
| Bolt-on mesh | `part_<category>_<id>` |
| Mount | `socket_<slot>`, such as `socket_rear_wing` |
| Detail mesh | `car_<id>_body_lod1`, `car_<id>_body_lod2` |
| Collision hull | `car_<id>_collision` |

Apply object scale and rotate wheel geometry so its local axle runs through the wheel origin. Keep body panels and brakes separate. Measure each car's wheelbase and track against its data file after importing. Carry socket transforms across LODs and keep a low-poly collision hull separate from render geometry.

Use shared clearcoat paint, rubber, glass, chrome, carbon and emissive materials. Target at most 120k triangles for hero LOD0, about half for LOD1 and a fifth for LOD2. Traffic models stay under 15k and regular props under 3k. Render a preview for every model and part for review. Use LFS for heavy sources and texture atlases. Keep generated Blender backups local.

## Modular roster

The garage and Test Track load shells for Ignition, Finch, Rook, Vesper, Lark and Strata. Each source scene in `art/blender/` contains its LOD collections, modular panels, wheel pivots, brake components, and a separate collision hull. Keep the meter scale and wheel centers fixed at ±0.82 m, with a 2.48 m wheelbase.

The runnable assets are in `game/assets/vehicles/` and `game/assets/parts/`. The Blender direction conversion happens at the Godot car art root. The aero modules are authored at the origin and keep the same orientation as their mounts, so the imported part can take its parent socket transform directly. The runtime car selects its shell at 32 m and 66 m. The hero shell retains paintable panels, cabin geometry and trim. It shares its socket locations with the simpler shells. Each hardware GLB contains centered axle pivots, a separate brake pivot at every corner, and a convex chassis hull. Godot binds the wheels and brakes to the suspension hubs and keeps brake calipers separate from wheel spin. Tire and rim choices resize the corresponding components while retaining the original axle centers. The convex hull supplies physical chassis contact and the raycast rig supplies tire contact.

Rebuild all of the source and runtime assets, render studio previews, and check the produced GLBs from the repository root:

```sh
bash tools/blender/rebuild_roster.sh --preview-dir build/art-previews
```

The build command replaces the generated Blender files and matching GLB exports. Use `--car lark --car strata` to rebuild only those cars. Back up manual edits to generated files before rebuilding. To check reviewed meshes after a manual export, run the validator and Godot import directly. The four aero parts share an editable `aero_kit.blend` and are rendered together. CI checks their names and mesh budgets plus the car scale, LOD order, socket orientation and in-game attachment.

The generator bakes local ambient occlusion per face corner using 24 hemisphere samples and a 0.65 m search radius. It bakes after simplifying each shell and exports the result as vertex colors. Godot multiplies the factory or fitted paint by those colors, so color swaps keep the shading. These are lightweight shell bakes intended for the garage and open-world vehicles. Phase 4 extends the pipeline to modular roads and the Harbor City kit.

## Ignition prototype

The Phase 1 coupe's Blender source is in `art/blender/ignition_prototype.blend`. The Phase 1 build imported `game/assets/ignition_prototype.glb` and generated its wheels at runtime. The shell uses roughly four metres of body length and the baseline physics rig uses a 2.48 m wheelbase.

To regenerate the two assets and render an optional studio preview from the repository root:

```sh
blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 \
  --python tools/blender/build_prototype.py -- --preview /tmp/ignition-prototype.png
```

The script replaces those two prototype assets. Use the modular roster command to rebuild the cars used in the current game.


## Harbor City kit

The cargo gantry and street lamp are Blender meshes at meter scale. Their editable source is `art/blender/harbor_props.blend`. Use this command from the checkout root to rebuild the source and the two runtime GLBs:

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python tools/blender/build_harbor_props.py

The main pass uses smooth spline road strips with joined markings and solid rail segments. The same material and geometry helpers build the street grid, slabs, side streets, curbs and the tunnel. Detail cells group windows, lamps, cargo and foliage. The terrain, skyline and all road collision stay loaded when detail cells attach or detach.

## High Poly vehicle detail

The detail exporter creates close-range exterior meshes for all seven cars using their existing body dimensions, collision hulls, and wheel positions. It separates the painted shell, cabin, rear lights, spinning wheels, and suspension-mounted calipers. High Poly uses these meshes for third-person driving and the garage, then uses the normal LODs at longer distances. The original detailed Strata source is saved as `art/blender/strata_detail.blend`.

```sh
blender -b --factory-startup --disable-autoexec --python-exit-code 1 -t 5 \
  --python tools/blender/build_detail_cars.py -- --preview-dir build/art-detail
```

Each detail export has about 61,000–64,000 triangles including its wheels and brakes. Custom paint applies to the clearcoated body, roof, and mirror housings. Custom tires and rims show their fitted geometry and colors.

The city importer in `tools/world/import_city_tiles.py` reconstructs clipped footprints from roof silhouettes, retains source pavement triangles, and samples a 113 × 113 terrain grid per tile. Modelled entrances, street projections and roofs are generated from each outline. Façade bay widths and floor heights use metres, so the windows retain a believable scale around the player car. The source layouts are optional private inputs. See [the district inventory](WORLD_STYLE.md).
