# YEMG RACING — Godot 3D migration

This folder starts the transition from the existing Kotlin/Canvas racing demo to a Godot 4 3D project.

## Current foundation
- Godot 4 scene and GDScript world.
- 10 selectable vehicle entries (5 hypercars, 5 superbikes).
- Six procedural circuit layouts: Neon City, Desert Run, Coastline, Mountain Pass, Pro Circuit, Rain Night.
- 3D environment lighting, metallic paint materials, chase camera, basic acceleration/braking/steering, nitro HUD and touch buttons.

## Important current limitations
The vehicle bodies and roads are generated from primitive meshes for the first engine prototype. They are not yet licensed, detailed production vehicle models, and the driving simulation is a lightweight prototype—not realistic tire/suspension physics. This folder is not yet wired into the currently installable Kotlin APK. The Godot validation workflow checks that the project imports and scripts parse. Next milestones: replace primitive vehicle meshes with detailed PBR models, build track mesh geometry with proper curbs/colliders, implement wheel/suspension physics, and set up Android export to generate the Godot APK.


## Cuban tricycle roster and circuits

The game now includes four original Blender-built GLB passenger vehicles: the classic Cuban bicitaxi, a motorized mototricycle, a solar electric tricycle and an ecotaxi. Their three wheel assemblies expose named spin pivots; Godot binds those pivots to the vehicle speed while keeping separate suspension anchors for physics.

Seven Cuban-inspired circuits are available in the track selector:

1. La Habana — Malecón and colonial waterfront streets.
2. Trinidad — colonial streets and elevation changes.
3. Cienfuegos — bay promenade and Caribbean waterfront.
4. Viñales — mogotes and rural valley roads.
5. Camagüey — irregular historic streets and plazas.
6. Santiago de Cuba — hillside harbour route at night and in rain.
7. Varadero — tropical beach and coastal road.

Track scenery is generated from lightweight static meshes for Godot's Compatibility renderer. These are stylized, game-ready interpretations rather than photogrammetric replicas. Validate vehicle scale, wheel contact, collision and frame rate on the target Android device before release.
