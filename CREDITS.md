# APEX / Series IV

Kaisei is a fictional marque. The K34 is an original, unbadged interpretation of a late-1990s Japanese performance coupe. The supplied reference pictures guided its stance, body proportions, split spokes, rear wing and lighting. The project builds the car from geometry and the environment from authored shapes, procedural fields and lettering.

The Solis V10 is an original mid-engine design. Its body sections, lamp assemblies, chassis, cabin, engine, wheels, livery and sounds were created for this game. The Last Light cinematic uses the recorded state of the six vehicles in a separate Blender scene. The onboard film and interactive replay use the same race data in Godot. The music, race mix and on-screen graphics are original.

The game includes three fictional layouts, Alpine Ring, Shiosai Bay and Red Mesa. The road, buildings, vegetation, mountain relief, bridge, cranes, vessels, sandstone formations, wind farm, driver, cockpit, engine bay, aero parts, gauge faces, race liveries and graphics were created for APEX. Course cards show the game itself. The engine bank and effects are synthesized from oscillators, pulse timing, noise, filters and envelopes. No downloaded car model, real engine sample or photographic environment is used in this release.

## Runtime and authoring tools

The Windows version uses [Godot Engine 4.6.3](https://godotengine.org/download/archive/4.6.3-stable/). See the bundled [MIT license](licenses/Godot-LICENSE.txt) and [third-party notices](licenses/Godot-COPYRIGHT.txt).

The cars and their separate rendering studio were built with [Blender](https://www.blender.org/). The procedural generators use Python, NumPy, Pillow and OpenCV. The Series III film shows the game running in Godot, including automated driving and in-game replays. FFmpeg encodes the offline video. No outside footage or soundtrack is included. The optional Alpine Ring browser prototype uses [Three.js](https://threejs.org/) under its [MIT license](licenses/Three-LICENSE.txt).

## Fonts

The Barlow, Barlow Condensed and Oxanium families came through Fontsource. The SIL Open Font License and authors' notices are included for [Barlow](licenses/barlow-license.txt), [Barlow Condensed](licenses/Barlow-Condensed-OFL.txt) and [Oxanium](licenses/oxanium-license.txt).

## Earlier project files

The source workspace retains unused materials from the earlier prototype. The Windows export excludes them. The browser build imports its assets explicitly and omits the legacy public folder. Those older files were from Poly Haven under [CC0](https://polyhaven.com/license) and correspond to [Alps Field](https://polyhaven.com/a/alps_field), [Asphalt Track](https://polyhaven.com/a/asphalt_track), [Sparse Grass](https://polyhaven.com/a/sparse_grass), [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) and [Grasslands Sunset](https://polyhaven.com/a/grasslands_sunset).
