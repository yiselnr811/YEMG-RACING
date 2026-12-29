# TRIKE — production asset pipeline (Cuba)

This folder defines the reproducible source-to-game pipeline. The existing Blender scripts and Godot scenes remain intact.

## Asset sources to use

### Geography (authoritative base)
- Cuba extract: https://download.geofabrik.de/central-america/cuba-latest.osm.pbf
- Geofabrik index and alternate formats: https://download.geofabrik.de/central-america/cuba.html
- OSM attribution/license: https://www.openstreetmap.org/copyright
- CIA Cuba map reference: https://www.cia.gov/resources/map/cuba/
- UN Cuba administrative/transport reference: https://digitallibrary.un.org/record/3894699/files/3401_Rev-_1.pdf

The OSM extract is the geographic source for coastline, mapped roads, settlements, buildings and natural features. OSM coverage is not complete everywhere; do not fabricate missing road geometry and do not present the extract as a survey-grade map. The game must show attribution and comply with ODbL for derivative databases.

### PBR materials and HDRI
- Poly Haven (CC0): https://polyhaven.com/
- ambientCG (CC0): https://ambientcg.com/
Download individual materials only after checking that the asset page and archive license are CC0. Prefer 1K/2K maps for mobile; use Base Color, Normal (OpenGL), Roughness, and optional AO/Metallic. Pack maps into ORM only in a documented import step.

### Cuban and Caribbean models
- Sketchfab Cuba search: https://sketchfab.com/search?features=downloadable&q=Cuba&type=models
- Sketchfab bicitaxi search: https://sketchfab.com/search?features=downloadable&q=bicitaxi&type=models
- Grab3D Tuk-Tuk CC0 candidate: https://grab3d.com/3d-model/tuk-tuk
Every download is individually license-gated. Only import downloadable assets with explicit commercial redistribution permission (CC0/CC-BY); preserve author, source URL, license, and attribution. Do not bundle NC, ND, editorial-only, or unclear-license assets.
- BlenderKit and Fab are optional discovery catalogs, not assumed free sources.

## Generated assets in this branch
The visual-quality pass now instantiates the generated GLBs in the relevant Godot tracks: the palm and colonial-house assets in urban/coastal scenery, the Capitolio in the Havana circuit, and the mogote in Viñales. If an asset is unavailable, the existing procedural visual fallback remains active.

Run:
```bash
blender --background --python godot/tools/blender/build_cuban_environment_kit.py -- godot/assets/environment
```
Outputs four GLBs: Cuban palm, colonial townhouse, stylized Capitolio landmark, and Vinales mogote. These are original game-ready starter assets, not photogrammetric replicas. Landmark detail must be refined against photo references before calling it a faithful replica.

## Cuba OSM preprocessing
A reproducible GitHub Actions workflow now downloads the current Geofabrik Cuba PBF and exports a GeoPackage with road, building, administrative-boundary, settlement, natural-area and coastline layers:
- Workflow: `.github/workflows/trike-cuba-geodata.yml`
- Trigger: push to the geography pipeline or manual `workflow_dispatch`.
- Artifact: `TRIKE-Cuba-OSM-Geodata` (30-day retention).
- CRS: EPSG:4326 (WGS 84).
- Attribution and ODbL notices are included in the artifact.

The local `export_cuba_osm.py` script remains available for GeoJSON authoring with pyrosm/geopandas. Never include the raw PBF or full-country GeoPackage in the Android APK. The next GIS stage must cut geographic tiles for each actual circuit, preserve the road centerlines, and verify every playable route against its real-world geometry.

## Mobile budget
- Godot Compatibility renderer; no real-time GI/SSAO.
- 1K textures for props, 2K hero assets; compress for Android.
- LOD0 near camera, LOD1 mid-distance, billboard/impostor far away.
- Share materials/meshes; instance repeated palms and street furniture.
- Split Cuba into geographic tiles/circuit scenes; do not build the entire island as one dense scene.
- Bake lighting and collision; keep visual meshes separate from simplified collision.
- Redmi Note 9 / Android 9 is the baseline test device.

## Current status
- Blender source scripts generate the four environment GLBs during the Godot Android workflow.
- The Godot visual pass references those generated GLBs with procedural fallbacks.
- The OSM extraction workflow is committed and must complete successfully before the GeoPackage artifact exists.
- Route-specific GIS tiles, detailed PBR texture archives, external downloadable model imports, visual review and Android device validation remain separate gates.
No asset is marked production-approved until its import, appearance, license and device-performance checks pass.
