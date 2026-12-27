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
Run:
```bash
blender --background --python godot/tools/blender/build_cuban_environment_kit.py -- godot/assets/environment
```
Outputs four GLBs: Cuban palm, colonial townhouse, stylized Capitolio landmark, and Vinales mogote. These are original game-ready starter assets, not photogrammetric replicas. Landmark detail must be refined against photo references before calling it a faithful replica.

## Cuba OSM preprocessing
```bash
python3 -m pip install pyrosm geopandas shapely pyproj
mkdir -p data
curl -L --fail https://download.geofabrik.de/central-america/cuba-latest.osm.pbf -o data/cuba-latest.osm.pbf
python3 godot/tools/geography/export_cuba_osm.py
```
Outputs GeoJSON layers under `godot/assets/geography/cuba`. Use these as the source for a separate Blender/Godot map-import stage. Never include the raw PBF in APK or runtime. Use the OSM road network to create circuit centerlines and map tiles, then verify each playable route against its real-world geometry.

## Mobile budget
- Godot Compatibility renderer; no real-time GI/SSAO.
- 1K textures for props, 2K hero assets; compress for Android.
- LOD0 near camera, LOD1 mid-distance, billboard/impostor far away.
- Share materials/meshes; instance repeated palms and street furniture.
- Split Cuba into geographic tiles/circuit scenes; do not build the entire island as one dense scene.
- Bake lighting and collision; keep visual meshes separate from simplified collision.
- Redmi Note 9 / Android 9 is the baseline test device.

## Current status
The two scripts are source pipeline additions. Actual OSM extraction, external model downloads, license evidence capture, GLB import into Godot scenes, visual review and APK/device validation are separate required gates. No asset is marked production-approved until those gates pass.
