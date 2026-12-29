# TRIKE — Geographic world, authentic assets and Android performance standard

## Product-level world layout

TRIKE uses two complementary layers; they are not one continuous, fully detailed open world.

1. **Cuba overview map**: a geographically faithful island overview, built from the Cuba OSM extract and checked against authoritative geographic references. It shows the real coastline, provinces, principal settlements, road network, bays, keys/cayos and Isla de la Juventud. The overview is a navigation/select layer, not a dense 3D driving scene. Use simplified terrain, vector coast/road lines, province boundaries and labels; stream or load only the selected region.
2. **Independent playable circuits**: each circuit is a separate scene/tile derived from real road geometry and real landmarks. Preserve road connectivity and alignment. Circuit boundaries, start/finish, racing direction and safe playable width are authored on top of the real road network; do not invent roads to make a route close. When OSM has no reliable data, mark the gap for manual reference validation rather than fabricate geometry.
3. **Regional asset streaming**: load only the selected circuit, its nearby environment and the chosen vehicle. Release the previous circuit resources when leaving it. Do not ship the whole-country GeoPackage/PBF as a runtime resource.

## Geographic truth and authoring

- Source: Geofabrik Cuba OSM extract; CRS EPSG:4326. Reproject local circuit geometry to a suitable metric CRS (UTM zone 17N for Havana) for distances, widths and elevation handling.
- Keep original OSM identifiers/tags where practical so every generated road/building can be traced back to its source feature.
- Validate circuit geometry: connected road segments, no accidental self-intersections, no zero-length segments, plausible widths, continuous surface, and a closed route where the game mode requires a lap.
- Verify landmarks and road names against photographs and reputable geographic references. OSM is community mapping, not survey-grade truth; record missing/uncertain coverage.
- Keep OSM attribution visible in credits and include ODbL notices for the derived database. Keep third-party asset licenses and attributions in ASSETS_LICENSES.md.

## Vehicle production standard — Blender

Every playable tricycle is an individually authored model, not a generic tuk-tuk recolor.

### Reference package
For each vehicle, collect a reference sheet with front, rear, both sides, three-quarter views, roof/interior and close-ups of distinguishing components. Prefer photographs of the exact Cuban vehicle variant. Record source URL, author/photographer, license/permission and date. Do not treat one perspective photo as sufficient for accurate dimensions.

### Measurement sheet
Create a per-vehicle dimensions file before final modeling. Record overall length/width/height, wheel diameter and width, front/rear track, wheelbase, ground clearance, seat/roof height, body panel dimensions and passenger/cargo layout. Use measured dimensions when available; otherwise label estimates and document the scale reference. Blender scene units are metres; apply transforms and keep wheel pivots, suspension anchors and origin consistent with the game physics.

### Geometry and material deliverables
- Clean topology, real thickness on visible panels, correct wheel proportions, functional steering/wheel pivots and separate collision proxies.
- High-quality hero source mesh plus a mobile mesh. Do not merely decimate the hero mesh without checking silhouette, normals and UVs.
- UV unwrap with consistent texel density; packed texture atlases where sensible.
- PBR maps: Base Color, Tangent-space Normal (OpenGL convention), Roughness, Metallic only where physically justified, and optional AO. Use calibrated roughness/metalness; avoid making all paint metallic.
- Texture targets: 1K for most mobile vehicle maps; reserve 2K for hero close-up assets only after profiling. Compress textures for Android.
- Export GLB with named materials/nodes, metre scale, correct forward/up orientation and no hidden duplicate geometry.

### Quality gates
A vehicle is not approved until reference provenance, dimensions, Blender scene, GLB import, wheel pivots, collision fit, material maps and Android frame-time/memory checks pass. Maintain both source .blend and exported .glb.

## Cuban buildings and landmark standard

- Ordinary buildings may use a small library of measured architectural families (colonial townhouse, eclectic facade, modern block, rural home), but variation must be driven by local building footprints and facade references.
- **Major landmarks must have their own authored models** based on multiple photo references and known proportions. No generic building substitution for the Capitolio, Gran Teatro de La Habana, Castillo del Morro, Catedral de La Habana, Plaza de la Revolución memorial, Trinidad's historic core, Cienfuegos' Palacio de Valle, Santiago's Castillo del Morro, or other designated signature sites.
- Each landmark receives its own reference sheet, dimension/scale notes, Blender source, optimized mobile LODs, UVs and PBR materials. Stylized fallback geometry must be clearly marked as placeholder, never presented as a faithful replica.
- Keep collision geometry simple and separate from visible architecture. Reuse trim sheets and material atlases for ordinary buildings; hero landmarks may use unique texture sets.

## Android 9 / Redmi Note 9 performance policy

- Godot 4 Compatibility renderer as the baseline. Avoid real-time global illumination and expensive screen-space effects.
- Separate visual meshes from simplified collision meshes. Use baked lighting where practical.
- LOD0 near camera, LOD1 mid-range, LOD2/billboard or merged low-poly silhouettes far away. Set per-asset thresholds from device profiling.
- Instance repeated palms, street furniture and ordinary facade modules. Share materials and atlases to reduce draw calls.
- Use circuit-sized scenes, occlusion and distance culling; avoid loading full Havana, much less all Cuba, into one scene.
- Prefer compressed textures, conservative material count and mobile-friendly mesh budgets. Keep physics bodies limited to vehicles, barriers and essential collision.
- Profile on the actual Redmi Note 9 / Android 9 baseline: startup time, memory, thermal behaviour, sustained FPS and frame-time spikes. Desktop success or APK export alone is not device validation.

## Current implementation status (do not overstate)

- The Cuba GeoPackage pipeline exists and successfully produced the country source artifact in an earlier run.
- A first Havana historic-centre extraction/GLB generation step is automated, but its first attempt failed because SciPy was missing from the runner. The workflow now installs SciPy; rerun and inspect its artifact before calling the 3D tile validated.
- Existing procedural Capitolio and other generated environment GLBs are starter placeholders, not final reference-built landmark assets.
- The existing seven circuit definitions are still placeholder local coordinates; they must be replaced/augmented with routes authored from real GIS roads and verified landmark locations.
- No final real-road circuit, full-island map integration, vehicle reference sheets/dimension approvals, final PBR asset set or Android 9 device performance sign-off is claimed by this document.
