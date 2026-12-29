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


## Ten distinct vehicle GLB files (CC0 1.0 Universal)

The Android Godot workflow fetches each GLB separately into the following unique path, so the ten selectable roster slots use ten distinct meshes. Mint declares these generic unbranded models CC0 1.0, including commercial use; these are not manufacturer replicas. Sources and original GLB artifact URLs:

| Game roster slot | Model source page | Artifact URL |
|---|---|---|
| YEMG VORTEX GT (car) | https://mint.gg/free-3d-models/supercar | https://cdn.mint.gg/owned-artifacts/aaf9f259c48b347ee9a6cd24e5f0cbcd5926c8b4fe7af542b1937079cbb38166 |
| YEMG APEX X (car) | https://mint.gg/free-3d-models/1990s-supercar | https://cdn.mint.gg/owned-artifacts/ccf62d51ba387661730e1a3e973722a0258295c9f859d4754fec6b9f4bd6a578 |
| YEMG FALCON R (car) | https://mint.gg/free-3d-models/electric-hypercar | https://cdn.mint.gg/owned-artifacts/1495d1869e98c9a1b51583a08fd4453417ec7c2b292acb8b7b286ff43016f111 |
| YEMG PHANTOM F (car) | https://mint.gg/free-3d-models/supercar-with-scissor-doors | https://cdn.mint.gg/owned-artifacts/61dc57a20997e48cb6992cf2407381c928fc6c00c15628b889b4033f86734563 |
| YEMG VOLTIS E (car) | https://mint.gg/free-3d-models/track-only-hypercar | https://cdn.mint.gg/owned-artifacts/0394d9f28ba8057f206d31d149bc96ae3bc75f30ea3f6017eb1e48ae346dae2c |
| YEMG NITRO K (bike) | https://mint.gg/free-3d-models/superbike | https://cdn.mint.gg/owned-artifacts/56a4c461fd53cb513425f558a8eacc92c839909f715924ebe9aae27c158431ce |
| YEMG ROSSO V (bike) | https://mint.gg/free-3d-models/adventure-touring-motorcycle | https://cdn.mint.gg/owned-artifacts/fd947c68bb3914a6dfb0c84f60284df45349e7534b0dd989edda188a7177f212 |
| YEMG STRIKER M (bike) | https://mint.gg/free-3d-models/electric-motorcycle | https://cdn.mint.gg/owned-artifacts/f788c9a2d6ab5d10788770d0889bac9f50d7ef3655d4833e4fed1e77d641453b |
| YEMG BLAZE R (bike) | https://mint.gg/free-3d-models/blue-street-motorbike | https://cdn.mint.gg/owned-artifacts/3e7e6206c66300fda648a0570a411fcea5dd0d38b7c32edf48e53ae11aaf799e |
| YEMG HAYATE S (bike) | https://mint.gg/free-3d-models/blue-motocross-bike | https://cdn.mint.gg/owned-artifacts/273b6949bb8f19f137d52657a2eca9b8b40d5253734500bd6dc1951b3e22d874 |

Mint's vehicle library license page: https://mint.gg/free-3d-models/collection/vehicles (CC0 1.0 Universal, permission to copy, modify and ship commercially). CI downloads are intentionally not committed to Git; they are imported and packaged into the APK during the workflow.

## Bundled car models — Kenney Car Kit (CC0 1.0)

The following five distinct, unbranded GLB meshes are committed under `godot/assets/vehicles/` and mapped to the five fictional YEMG car slots:

| YEMG slot | File | Source model |
|---|---|---|
| VORTEX GT | `car_vortex.glb` | Kenney Car Kit — Race |
| APEX X | `car_apex.glb` | Kenney Car Kit — Race Future |
| FALCON R | `car_falcon.glb` | Kenney Car Kit — Sedan Sports |
| PHANTOM F | `car_phantom.glb` | Kenney Car Kit — SUV Luxury |
| VOLTIS E | `car_voltis.glb` | Kenney Car Kit — Hatchback Sports |

Source collection: https://github.com/Papyszoo/CC0-Public-Domain-Models/tree/main/packs/kenney-car-kit
Source manifest: https://github.com/Papyszoo/CC0-Public-Domain-Models/blob/main/packs/kenney-car-kit/store-manifest.json

The source repository identifies the models as CC0 public-domain assets. They may be used, modified and redistributed commercially without attribution. The five binaries total approximately 0.98 MB before APK compression. They are generic game models, not licensed replicas of real manufacturers.

The five motorcycle slots remain procedural while five distinct bike models are sourced, license-checked and integrated. Model scale, orientation, wheel pivot animation and appearance still require visual testing on an Android device.


## Five motorcycle models (CC0 1.0 Universal)

Five original, unbranded motorcycle GLB assets are downloaded by the Android build workflow from the 3DAssets.dev "Motorcycle Racing and Street Bikes" pack. The pack is dedicated under CC0 1.0 Universal; commercial use, modification and redistribution are permitted without attribution. Source manifest: https://3dassets.dev/api/v1/packs/motorcycle-racing-and-street-bikes

- `bike_nitro.glb` — Prototype grand prix bike, asset 15416.
- `bike_rosso.glb` — Superbike, asset 15415.
- `bike_striker.glb` — Supersport middleweight, asset 15422.
- `bike_blaze.glb` — Lightweight single-cylinder racer, asset 15421.
- `bike_hayate.glb` — Flat-track twin, asset 15420.

The build pins immutable versioned CDN URLs and bundles the files into the offline APK. The CI runs a lossless dequantization pass to remove `KHR_mesh_quantization`, which Godot 4.4 cannot import directly, before importing the models. Vehicle physics and colliders remain implemented by the game.


## TRIKE Cuba asset-source policy and pipeline

Primary geography: Geofabrik Cuba OSM extract (https://download.geofabrik.de/central-america/cuba-latest.osm.pbf), with attribution to © OpenStreetMap contributors and ODbL compliance (https://www.openstreetmap.org/copyright). OSM-derived databases must follow the ODbL; include attribution in the game credits and distribute required database notices.

PBR discovery libraries:
- Poly Haven: https://polyhaven.com/ — CC0; verify each asset record.
- ambientCG: https://ambientcg.com/ — CC0; verify each downloaded archive.
Use Base Color, Normal (OpenGL), Roughness and optional AO/Metallic maps. Do not imply these textures are already bundled until the files are committed.

Cuba model discovery:
- Sketchfab downloadable Cuba models: https://sketchfab.com/search?features=downloadable&q=Cuba&type=models
- Sketchfab bicitaxi models: https://sketchfab.com/search?features=downloadable&q=bicitaxi&type=models
- Grab3D Tuk-Tuk candidate: https://grab3d.com/3d-model/tuk-tuk
Each model requires per-item license verification. Only CC0 or CC-BY assets with redistribution permission may ship; preserve creator, source URL and license. Catalog presence alone does not establish free/commercial rights.

Generated starter GLBs:
- palm_cuban_game_ready.glb
- havana_colonial_townhouse.glb
- havana_capitol_landmark_stylized.glb
- vinales_mogote_environment.glb
Generated by godot/tools/blender/build_cuban_environment_kit.py. These are original starter assets, not exact photogrammetric replicas.


## TRIKE first production slice — Havana and four Cuban tricycles

The first production branch now builds the Malecón–Prado route directly from the OpenStreetMap road graph using `godot/tools/gis/build_havana_malecon_prado_route.py`. The build accepts only a closed connected cycle that contains mapped Malecón and Prado road segments, checks OSM one-way direction, limits route gaps and writes a versioned attribution/licence record. It fails rather than drawing a synthetic road connector when the graph cannot prove the loop. The route is generated during GitHub Actions before Godot import and packaged offline in the APK.

- Source: OpenStreetMap contributors via Overpass API — https://www.openstreetmap.org/copyright
- Licence: ODbL 1.0 — https://opendatacommons.org/licenses/odbl-1-0/
- Runtime file: `godot/assets/geography/havana_malecon_prado_route.json` (generated by CI)
- Gameplay and visual validation on the actual Redmi Note 9 remains a release gate; an OSM graph check is not proof of road access, traffic safety or visual correctness.

Original Blender-authored Havana assets are generated by `godot/tools/blender/build_cuban_environment_kit.py`:
- `havana_colonial_townhouse.glb`
- `havana_eclectic_corner_block.glb`
- `havana_art_deco_facade.glb`
- `havana_malecon_seawall.glb`
- `havana_capitol_landmark_stylized.glb`
- `palm_cuban_game_ready.glb`

These are original game-art interpretations of Cuban architectural families, not photogrammetry or claims of exact replicas of specific protected buildings. Blender source scripts are retained in the repository.

The four TRIKE vehicle GLBs are authored by the project:
- `bicitaxi_clasico.glb`
- `mototriciclo_cubano.glb`
- `triciclo_electrico_solar.glb`
- `ecotaxi_cubano.glb`

The shared `godot/tools/blender/trike_pbr.py` library creates packed, material-family-specific Base Color, Roughness and tangent Normal maps (512 px minimum; selected paint, wood, mineral and solar surfaces 1024 px). CI rejects flat maps and validates imported texture dimensions. This is an authored procedural PBR pipeline; it must still pass visual review and device performance profiling before being described as final production art.

## Integrated Cuba geography — OpenStreetMap / Geofabrik

- **Country overview:** `godot/assets/geography/cuba_overview.json` contains a simplified WGS84 outline of Cuba and Isla de la Juventud derived from OSM administrative boundaries.
- **Havana route:** `godot/assets/geography/havana_centro_route.json` contains a 1.94 km candidate route derived from mapped street centerlines around the Capitolio. It is a GIS candidate, not yet certified for traffic direction, access, surface, safety or gameplay.
- **Attribution:** © OpenStreetMap contributors — https://www.openstreetmap.org/copyright
- **Extract source:** Geofabrik Cuba — https://download.geofabrik.de/central-america/cuba.html
- **Database license:** Open Database License (ODbL) 1.0 — https://opendatacommons.org/licenses/odbl/1-0/
- The in-game map overlay displays the OSM attribution. Keep this notice with any redistribution of the derived geographic database. Verify route geometry and ODbL share-alike obligations before release.
