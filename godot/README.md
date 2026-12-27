# TRIKE — Isla en 3 ruedas by YEMG

TRIKE is a 3D racing game inspired by Cuban passenger tricycles, designed to be approachable to players around the world. Its official identity is **TRIKE — Isla en 3 ruedas by YEMG**. The supplied official logo is the visual reference for splash screen, app icon, menus, loading screens and promotional art.

## Current foundation
- Godot 4 scene and GDScript world.
- Four selectable Cuban tricycles only: classic bicitaxi, motor tricycle, solar electric tricycle and ecotaxi.
- Seven Cuban city circuits only: Havana, Trinidad, Cienfuegos, Viñales, Camagüey, Santiago de Cuba and Varadero.
- 3D environment lighting, metallic paint materials, chase camera, basic acceleration/braking/steering, nitro HUD and touch buttons.

## Important current limitations
The four tricycle bodies are Blender-generated GLB assets with PBR materials and animated wheel pivots. CI regenerates them from source scripts before import. City circuits use smooth closed spline ribbons, asphalt material, shoulders, road markings, collision decks, guardrails and location-specific Cuban scenery. Physics remains an arcade-oriented prototype; validate wheel contact, collisions and frame rate on the target Android device before release.


## Cuban tricycle roster and circuits

The game includes four original Blender-built GLB passenger vehicles and the selectable roster excludes all cars and motorcycles: the classic Cuban bicitaxi, a motorized mototricycle, a solar electric tricycle and an ecotaxi. Their three wheel assemblies expose named spin pivots; Godot binds those pivots to the vehicle speed while keeping separate suspension anchors for physics.

Seven Cuban-inspired circuits are available in the track selector:

1. La Habana — Malecón and colonial waterfront streets.
2. Trinidad — colonial streets and elevation changes.
3. Cienfuegos — bay promenade and Caribbean waterfront.
4. Viñales — mogotes and rural valley roads.
5. Camagüey — irregular historic streets and plazas.
6. Santiago de Cuba — hillside harbour route at night and in rain.
7. Varadero — tropical beach and coastal road.

Track scenery is generated from lightweight static meshes for Godot's Compatibility renderer. These are stylized, game-ready interpretations rather than photogrammetric replicas. Validate vehicle scale, wheel contact, collision and frame rate on the target Android device before release.


## Official brand identity

- Game name: **TRIKE**.
- Official tagline: **ISLA EN 3 RUEDAS**.
- Brand signature: **by YEMG**.
- Official logo: supplied by the project owner on 2026-12-27. Do not redraw, replace, recolor, distort or generate a substitute. Preserve the original artwork and proportions when preparing platform-specific crops. The original image is retained as the canonical brand source and must be used unchanged for the Godot splash/app icon.
- Android display name and exported APK filenames now use TRIKE. The application package ID remains `com.yemg.racing3d` to preserve install/upgrade compatibility with existing test builds.

