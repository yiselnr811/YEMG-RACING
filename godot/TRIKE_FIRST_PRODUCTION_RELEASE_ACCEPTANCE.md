# TRIKE — First production release acceptance

This file is a release gate, not a wish list. The first release is a finished playable slice. Starter assets, greyboxes, generic stand-ins and placeholder scenery do not satisfy it.

## Product baseline

- Engine: Godot 4.4.1, Compatibility renderer.
- Device baseline: Redmi Note 9, Android 9.
- Android deliverables: ARMv7 and ARM64 APKs from GitHub Actions.
- All single-player modes, records and virtual currency must work offline.
- Keep the official TRIKE — ISLA EN 3 RUEDAS by YEMG identity.

## First playable circuit — La Habana

The first circuit is the only launch circuit until it passes the gates below. Its route must follow a verified real-world Havana road route. Do not close an open route by drawing an invented connector. Route metadata must include source, road names, coordinate reference system, route length, direction, start/finish, and a review status.

Required finished scene:
- Complete closed lap with a legal start/finish crossing and no fabricated road link.
- Road surface, shoulders, curbs, intersections, collision deck, barriers where appropriate, start/finish, signs and track limits.
- Authored Cuban streetscape: recognizable Havana building families, facades, balconies, doors, windows, street furniture, palms and local details. Signature landmarks must be individually modeled from multiple references; no box-building or generic Capitolio stand-ins.
- UVs and material sets appropriate for the scene; lighting baked or inexpensive for Compatibility.
- Stable collisions, recoverable driving surface, and tested lap timing.
- Circuit-sized scene; no full-country OSM database in the APK.

## First four production vehicles

1. Bicitaxi clásico cubano.
2. Mototriciclo cubano.
3. Triciclo eléctrico solar.
4. Ecotaxi cubano.

Each is an individually authored, recognizable model based on multiple reference views and a documented dimension sheet. Each must include:
- Real-world scale, correct wheel count and proportions, visible passenger/driver layout and distinctive construction.
- Separate named wheel pivots, steering, suspension anchors, collision proxy and mobile LOD.
- Clean topology, UV unwrap, named materials and source Blender file retained beside the exported GLB.
- Physically meaningful PBR Base Color, tangent Normal and Roughness maps. Metallic only on actual metal. Texture resolution and compression must be justified by device profiling.
- No flat procedural fallback model may be counted as a finished vehicle.

## TRIKE PREDICT — virtual predictions

The first implementation is a closed-loop, offline virtual-Chavitos system:
- Separate TRIKE balance; never share or synchronize the MIBBOS balance.
- Chavitos are non-cash, non-transferable, have no deposit, withdrawal or redemption.
- Predictions are opened before a race and locked at the start.
- A stake is reserved from the balance; it cannot be reused while the prediction is open.
- Settlement uses the authoritative completed race result, not a client-supplied winner or editable local claim.
- Show the event, options, rules, fixed odds or payout formula, lock time, settlement, history and balance changes.
- Include stake limits, one active prediction per event per account, idempotent settlement and protection against negative balances or duplicate claims.
- Do not enable real-money betting, cash-out, deposits, withdrawals or token conversion in this release. Any later real-value feature requires separate legal, age, identity, payments, fraud and jurisdiction review.

## Performance and release gates

- Import and run with Godot 4.4.1 Compatibility renderer.
- CI checks GLB import, material maps, mesh bounds, wheel pivots, collisions, startup, route closure, lap crossing and Android manifest.
- Profile on the Redmi Note 9: sustained frame rate, frame-time spikes, memory, thermal behaviour, startup, installation and long-session stability.
- A successful CI export is not proof of visual quality or physical-device compatibility.
- Do not remove draft status or label the first release complete until the device test and all visual/gameplay gates pass.

## Known gaps at the time this gate was added

- The existing Blender scripts generate authored geometry, but their embedded 128 px procedural maps are not production-grade PBR texture sets.
- The current environment kit includes starter assets; the generic procedural building scenery and stylized landmark are not accepted as final Havana art.
- The Havana route JSON is explicitly marked as a GIS candidate pending gameplay validation. Its geometry and loop closure must be checked against the source road network before release.
- Existing local credits and daily rewards are not a prediction market; TRIKE PREDICT has not yet been implemented.
- CI has passed the current asset-import and APK-export workflow, but that does not close any of the gaps above.
