# TRIKE — Unity URP prototype

This project is isolated from the Godot version. Unity Editor 2022.3.62f1 LTS and URP 14.0.11 are pinned for an Android OpenGL ES 3.0 baseline appropriate to test on Android 9 hardware.

## Cuba circuit roster
The catalog includes one original race layout inspired by a landmark or landscape in each of Cuba's 15 provinces, plus Isla de la Juventud:
1. La Habana — Malecón, Capitolio and Habana Vieja.
2. Artemisa — Soroa and Sierra del Rosario.
3. Mayabeque — Playa Jibacoa.
4. Matanzas — Varadero and Cuevas de Bellamar.
5. Cienfuegos — Punta Gorda and Palacio de Valle.
6. Villa Clara — Remedios.
7. Sancti Spíritus — Trinidad and Valle de los Ingenios.
8. Ciego de Ávila — Cayo Coco and Jardines del Rey.
9. Camagüey — Parque Agramonte and historic plazas.
10. Las Tunas — Manatí coast.
11. Holguín — Guardalavaca and Loma de la Cruz.
12. Granma — Bayamo and Sierra Maestra.
13. Santiago de Cuba — Castillo del Morro and the bay.
14. Guantánamo — La Farola and Baracoa.
15. Pinar del Río — Viñales and Mural de la Prehistoria.
16. Isla de la Juventud — Nueva Gerona and Punta Francés.

These are fictionalized racing routes inspired by real Cuban destinations, not exact surveyed road maps.

## Honest prototype status
The current scene builds procedural greybox road geometry and a temporary blockout vehicle. It is a technical vertical slice, NOT the final realistic art. The existing four GLB assets are copied into the Unity project by CI and glTFast is installed, but the final model-import/material/rigging pass is still required. Do not describe the prototype as photorealistic.

## Mobile target
Start with 30 FPS, low shadow distance, low shadow resolution, LOD bias under 1, and reduced anti-aliasing on devices with less than 2 GB reported graphics memory. Test sustained frame pacing, temperature, memory, input and installation on the Redmi Note 9 / Android 9. Increase quality only if the phone sustains it.

## Build
The workflow requires a valid Unity Personal/Pro license in the repository secret named UNITY_LICENSE. Without that secret, GitHub Actions cannot build the Unity APK. The existing Godot branch is preserved.
