# YEMG RACING — Godot 3D migration

This folder starts the transition from the existing Kotlin/Canvas racing demo to a Godot 4 3D project.

## Current foundation
- Godot 4 scene and GDScript world.
- 10 selectable vehicle entries (5 hypercars, 5 superbikes).
- Six procedural circuit layouts: Neon City, Desert Run, Coastline, Mountain Pass, Pro Circuit, Rain Night.
- 3D environment lighting, metallic paint materials, chase camera, basic acceleration/braking/steering, nitro HUD and touch buttons.

## Important current limitations
The vehicle bodies and roads are generated from primitive meshes for the first engine prototype. They are not yet licensed, detailed production vehicle models, and the driving simulation is a lightweight prototype—not realistic tire/suspension physics. This folder is not yet wired into the currently installable Kotlin APK. The Godot validation workflow checks that the project imports and scripts parse. Next milestones: replace primitive vehicle meshes with detailed PBR models, build track mesh geometry with proper curbs/colliders, implement wheel/suspension physics, and set up Android export to generate the Godot APK.
