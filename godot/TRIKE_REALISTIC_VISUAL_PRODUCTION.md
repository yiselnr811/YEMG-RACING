# TRIKE — Realistic visual production standard

Target: Godot 4.4.1, Compatibility renderer baseline, Redmi Note 9 / Android 9.

## Production order
1. Lock the reference silhouette and proportions for the classic Cuban bicitaxi.
2. Produce the hero vehicle as a clean, separately authored 3D asset; do not use box-built fallback bodywork as a final asset.
3. Validate real-world scale, wheel placement, ground contact, steering pivot and wheel spin pivots.
4. Author PBR materials with physically plausible albedo, metallic, roughness and normal response.
5. Import the GLB into Godot and validate it under the actual in-game daylight, camera and exposure.
6. Build one complete, representative Malecón road block before extending the full circuit.

## Hero bicitaxi requirements
- Reference-faithful three-wheel arrangement: one bicycle front wheel and two rear carriage wheels.
- Separate readable parts: bicycle frame, steering fork/handlebar, passenger carriage, canopy supports and roof, seats, mudguards, wheel rims/spokes, lamps and mechanical connections.
- No text or branding baked into textures. Apply the official TRIKE branding separately where approved.
- Real-scale dimensions should be measured against the supplied reference; the current Blender script's 3.05 m × 1.42 m × 2.12 m is only a provisional authoring estimate, not a verified specification.
- Preserve clean pivots and stable node names for wheels, steering, lights and detachable components.

## Mobile rendering budgets (initial targets, to be measured)
- Hero vehicle: 30k–80k triangles before LOD; create a reduced LOD for distant views.
- Hero textures: 1K by default; 2K only for close-up hero surfaces where memory permits.
- Keep material slots low and atlas small static details where practical.
- Avoid real-time global illumination, screen-space reflections and heavy post-processing on the Redmi baseline.
- Aim for stable 30 FPS first; measure frame time, draw calls, texture memory and thermal throttling in an installed APK.

## Acceptance gates
- Automated import, geometry bounds and material/PBR smoke test: `godot/tests/vehicle_visual_quality_gate.gd`.
- Visual inspection from front, side, rear and in-game chase camera against the user's actual reference photographs.
- Verify no black silhouette, floating wheels, clipped road, stretched UVs or visible ribbon spikes.
- Test drive, collision, wheel rotation, steering, brake lights and daylight/night lighting.
- APK validation on Redmi Note 9 / Android 9. A successful editor import or desktop screenshot alone is not acceptance.

## Reference policy
Do not replace the current GLBs, original logo, approved maps or route data until the replacement passes the gates above. AI-generated models are candidates, not final approved assets, until checked against the user's exact photographs and rig/pivot needs.
