# Decisions

| Decision | Reason |
| --- | --- |
| Godot 4.7.2 Standard and GDScript | The cloud already has this version. Godot's headless editor and open desktop exporters support reproducible CI. Keep simulation in GDScript until a profile identifies a concrete reason for native code. |
| Compatibility renderer first | It keeps graphics requirements low for development and supports early frame-time measurements. Review renderer features before the lighting polish pass. |
| Stylized semi-realistic art, authored in Blender | Give fictional cars recognizable silhouettes and period details, then use dusk, neon, weather, and elevation to distinguish routes. Use meters and forward −Y in Blender. |
| MIT for source and documentation | Contributors can reuse code and development notes with attribution. Original art and audio are reserved unless an asset is expressly granted a different license. |
| Bootstrap commit on `main` | The existing repository began with no refs, so the first runnable project supplies the base branch. Subsequent phases use conventional commits and PRs. |
| Vertical slice grows by verified milestones | Phase 1 uses one placeholder coupe. Phases 2 and 3 prove the data and art pipelines with three cars before scaling to the 12-car slice and 40-car full game targets. |
| CSV and JSON stay readable in Git | Data, dialogue and balance tables are reviewed as text. Git LFS handles Blender sources, model exchanges, recorded audio, and authored textures. |
| Player-friendly progression defaults | Start with automatic shifting, stability support, automatic clutch, and mechanical damage reduced. All story paths remain available on every difficulty. |
| Ship the three-car Cinder Coast vertical slice at v0.1.0 | The release covers the proven garage, two story acts and ten events with the Ignition, Finch, and Rook. Additional vehicles and regions are expansion work. |
| Keep closed-course timing dry unless the mission specifies conditions | Dynamic weather affects free roam. Personal-best comparisons use a consistent surface, and the story fog descent retains its authored conditions. |
| Use the Compatibility renderer for the photo lens | The depth-based photo effect and weather work with both desktop exports. Profile on real GPU hardware when available. |
| Continue v0.1.0 saves into Act 3 | The original completed step now leads directly into the Flats. Existing profile data retains its schema and the new decisions have separate keys. |
| Add the roadster as the first Phase 8 car | The Aster Vesper extends the existing Blender and parts pipeline while the broader roster continues in smaller batches. |
| Use the supplied cars as Low Poly exteriors | The four existing garage entries retain their builds and handling. The alternate bodies use their supplied color atlas, and their wheel meshes follow the existing suspension. |
| Make Low Poly the base style | Fresh profiles and Restore defaults select Low Poly. Earlier choices remain valid. A photorealistic version is future work. |
| Join three local map tiles into fictional districts at driving scale | North Beach Quarter, Port Meridian and Lantern Ridge share an explorable region. Existing campaign roads and garage IDs continue to serve existing saves. |
| Rebuild façades and batch street geometry | The original massing gives each neighborhood a street pattern and skyline. Repeated windows, storefronts and detail that changes with distance keep the mesh cost manageable. |
| Support street and region scales on the navigation board | A uniform map scale preserves road angles. The street view follows the car and the region view gives context for trips between districts. |
