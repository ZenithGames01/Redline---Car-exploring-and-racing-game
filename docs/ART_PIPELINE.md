# Art pipeline

In Blender, work in meters with Z up and −Y forward. The car root sits on the ground at the vehicle center. Export GLB with Blender's standard Y-up conversion. That gives a car facing +Z in Godot. Rotate the imported art root by 180° around Y once so runtime cars face Godot's −Z. The physics rig owns wheel poses and collision.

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

Phase 3 adds command-line export, scale and naming checks, batch LOD and collision generation, ambient occlusion baking, and wheel and part variants. Phase 4 extends the pipeline to modular roads and the Harbor City kit.
