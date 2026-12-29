extends SceneTree

const CLASSIC_BICITAXI := "res://assets/vehicles/bicitaxi_clasico.glb"
const MIN_EXTENTS := Vector3(2.60, 1.55, 1.10)
const MAX_EXTENTS := Vector3(3.60, 2.70, 1.95)
const MIN_MATERIALS := 3
const MIN_READABLE_MATERIALS := 2
const READABLE_LUMINANCE := 0.16

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed := load(CLASSIC_BICITAXI) as PackedScene
    if packed == null:
        push_error("TRIKE_REALISM_GATE: classic bicitaxi GLB failed to load")
        quit(1)
        return

    var vehicle := packed.instantiate() as Node3D
    if vehicle == null:
        push_error("TRIKE_REALISM_GATE: GLB root must be Node3D")
        quit(1)
        return

    root.add_child(vehicle)
    await process_frame

    var bounds := _world_bounds(vehicle)
    if bounds.size == Vector3.ZERO:
        push_error("TRIKE_REALISM_GATE: no renderable mesh geometry")
        vehicle.queue_free()
        quit(1)
        return

    var extents := bounds.size
    # GLB import may rotate the authored forward axis. Compare sorted dimensions
    # so this gate validates physical scale without assuming a particular axis.
    var dimensions := [extents.x, extents.y, extents.z]
    dimensions.sort()
    var expected := [MIN_EXTENTS.x, MIN_EXTENTS.y, MIN_EXTENTS.z]
    expected.sort()
    var maximum := [MAX_EXTENTS.x, MAX_EXTENTS.y, MAX_EXTENTS.z]
    maximum.sort()
    for i in range(3):
        if dimensions[i] < expected[i] or dimensions[i] > maximum[i]:
            push_error("TRIKE_REALISM_GATE: implausible model dimensions %s" % [extents])
            vehicle.queue_free()
            quit(1)
            return

    var counts := {"mesh_nodes": 0, "surfaces": 0, "materials": 0, "readable_materials": 0, "pbr_base": 0, "pbr_normal": 0, "pbr_roughness": 0}
    _inspect(vehicle, counts)
    if counts.mesh_nodes < 3 or counts.surfaces < 3 or counts.materials < MIN_MATERIALS:
        push_error("TRIKE_REALISM_GATE: insufficient visible geometry/material separation %s" % [counts])
        vehicle.queue_free()
        quit(1)
        return
    if counts.readable_materials < MIN_READABLE_MATERIALS:
        push_error("TRIKE_REALISM_GATE: model appears materially too dark or unlit %s" % [counts])
        vehicle.queue_free()
        quit(1)
        return
    if counts.pbr_base < 1 or counts.pbr_normal < 1 or counts.pbr_roughness < 1:
        push_error("TRIKE_REALISM_GATE: missing base/normal/roughness maps %s" % [counts])
        vehicle.queue_free()
        quit(1)
        return

    print("TRIKE_REALISM_GATE_PASSED | bounds=%s | metrics=%s" % [extents, counts])
    vehicle.queue_free()
    quit(0)

func _world_bounds(node: Node3D) -> AABB:
    var minimum := Vector3(INF, INF, INF)
    var maximum := Vector3(-INF, -INF, -INF)
    var found := false
    _accumulate_bounds(node, minimum, maximum, found)
    if not found:
        return AABB()
    return AABB(minimum, maximum - minimum)

func _accumulate_bounds(node: Node, minimum: Vector3, maximum: Vector3, found: bool) -> void:
    if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
        var instance := node as MeshInstance3D
        var box := instance.get_aabb()
        for x in [box.position.x, box.position.x + box.size.x]:
            for y in [box.position.y, box.position.y + box.size.y]:
                for z in [box.position.z, box.position.z + box.size.z]:
                    var point: Vector3 = instance.global_transform * Vector3(x, y, z)
                    minimum.x = minf(minimum.x, point.x)
                    minimum.y = minf(minimum.y, point.y)
                    minimum.z = minf(minimum.z, point.z)
                    maximum.x = maxf(maximum.x, point.x)
                    maximum.y = maxf(maximum.y, point.y)
                    maximum.z = maxf(maximum.z, point.z)
                    found = true
    for child in node.get_children():
        _accumulate_bounds(child, minimum, maximum, found)

func _inspect(node: Node, counts: Dictionary) -> void:
    if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
        var instance := node as MeshInstance3D
        counts.mesh_nodes += 1
        counts.surfaces += instance.mesh.get_surface_count()
        for surface in range(instance.mesh.get_surface_count()):
            var material: Material = instance.get_active_material(surface)
            if material is StandardMaterial3D:
                var standard := material as StandardMaterial3D
                counts.materials += 1
                if standard.albedo_color.get_luminance() >= READABLE_LUMINANCE:
                    counts.readable_materials += 1
                if standard.albedo_texture != null:
                    counts.pbr_base += 1
                if standard.normal_enabled and standard.normal_texture != null:
                    counts.pbr_normal += 1
                if standard.roughness_texture != null:
                    counts.pbr_roughness += 1
    for child in node.get_children():
        _inspect(child, counts)
