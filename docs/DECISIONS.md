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
