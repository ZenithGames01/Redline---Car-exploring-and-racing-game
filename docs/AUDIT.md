# Cinder Coast map remake audit

The working game is a Godot 4.7 project with a garage, seven player cars, a test track, campaign events and a Cinder Coast free-roam scene. The baseline regression run reported 360 passing assertions over 14 suites. Its highway checks covered all four corners. A rendered physics probe checked 547 Pine Valley grove roots, with the highest base 0.16 m below the terrain.

## What needed rebuilding

- Cinder Coast opened on a small, rectangular, eight-block harbor. Its grid and façades repeated quickly. The two extra city layouts and the mountain tile had no equivalent in that scene.
- The navigation board assumed a world just 1.1 km wide. It independently stretched both map axes to the panel, distorting road angles. It could not display the new districts or a legible street-level view.
- The two Hong Kong tiles and the San Francisco tile each contain a 2,600 m square in local coordinates. Aligning their local origins directly would put all three on top of each other. Raw GLBs also contain thousands of objects and plain building shells.
- The supplied exports identify geography. Their redistribution terms are unconfirmed. Private test builds can exercise these layouts under the project's existing supplied-asset workflow.

## What to keep

Keep the Godot vehicle simulation, garage, weather, race gates, rival lines and existing discovery IDs. They already have end-to-end tests. Use their real physics and saves for the new world. Rebuild the map view and the city streetscape around these systems. Review frame times separately on Chromebook hardware before making a hardware performance claim.
