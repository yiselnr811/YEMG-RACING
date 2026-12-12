# YEMG-RACING — Asset licensing

## Policy

Vehicle and environment assets included in the project must have a clearly documented license permitting redistribution inside a game. Prefer CC0 1.0 assets to avoid attribution requirements. Do not include assets marked non-commercial, editorial-only, or with unclear licensing.

## Candidate sources (not yet imported into the game)

- **Kenney Car Kit** — CC0 1.0 Universal; free for personal and commercial projects. Formats include glTF, FBX and OBJ. Source: https://kenney-assets.itch.io/car-kit
- **Mint CC0 vehicle catalog** — its catalog describes vehicle models as CC0 1.0, commercial use permitted; inspect the individual model page and package before importing. Source: https://mint.gg/free-3d-models/category/cars
- **Mint CC0 motorcycle catalog** — its catalog describes motorcycle models as CC0 1.0, commercial use permitted; inspect the individual model page and package before importing. Source: https://mint.gg/free-3d-models/collection/motorcycles

## Important limitation

CC0 generic vehicles do not constitute authentic manufacturer-specific replicas. The project must not label generic assets as official Bugatti, Koenigsegg, SSC, Hennessey, Rimac, Kawasaki, Ducati, BMW, Honda, or Suzuki models. Manufacturer-inspired fictional designs should avoid trademarks, badges, and claims of official affiliation unless separately authorized.

## Import checklist

- Keep original source and license evidence alongside each imported asset.
- Prefer GLB/glTF for Godot.
- Optimize geometry, textures, materials, and levels of detail for Android performance.
- Check scale, wheel pivot placement, collision, suspension compatibility, and gameplay camera before replacing existing vehicle scenes.
- This document records candidate sources only; assets are not considered integrated until the files are committed and tested in-game.


## Integrated external GLB models (Godot Android build)

The Godot Android workflow downloads two original, unbranded Mint CC0 models before importing the project. They are used as visual meshes across the fictional YEMG vehicle roster; the game retains individual handling/performance settings and raycast suspension anchors. The procedural meshes remain as a fallback when a download or GLB import is unavailable.

- **Supercar** — `godot/assets/vehicles/supercar.glb`; 18,666 triangles; 1.8 MB; embedded textures; CC0 1.0 Universal. Source model page: https://mint.gg/free-3d-models/supercar ; binary: https://cdn.mint.gg/owned-artifacts/aaf9f259c48b347ee9a6cd24e5f0cbcd5926c8b4fe7af542b1937079cbb38166
- **Superbike** — `godot/assets/vehicles/superbike.glb`; 19,734 triangles; 2.5 MB; embedded textures; CC0 1.0 Universal. Source model page: https://mint.gg/free-3d-models/superbike ; binary: https://cdn.mint.gg/owned-artifacts/56a4c461fd53cb513425f558a8eacc92c839909f715924ebe9aae27c158431ce

License evidence: model pages explicitly state CC0 1.0 Universal, commercial use permitted, no attribution required. Models are generic, not official manufacturer replicas. These binaries are fetched by CI rather than committed in Git; the runner packages them into the Godot APK. Confirmed runtime appearance and orientation still require APK/device testing.
