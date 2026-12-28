extends SceneTree

const VEHICLES := [
    "res://assets/vehicles/bicitaxi_clasico.glb",
    "res://assets/vehicles/mototriciclo_cubano.glb",
    "res://assets/vehicles/triciclo_electrico_solar.glb",
    "res://assets/vehicles/ecotaxi_cubano.glb"
]

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    for path in VEHICLES:
        var packed := ResourceLoader.load(path) as PackedScene
        if packed == null:
            push_error("VEHICLE_GLB_LOAD_FAILED: " + path)
            quit(1)
            return
        var root := packed.instantiate()
        if not root is Node3D:
            push_error("VEHICLE_GLB_ROOT_INVALID: " + path)
            root.queue_free()
            quit(1)
            return
        var counts := {"meshes": 0, "surfaces": 0, "materials": 0}
        _inspect(root, counts)
        if counts.meshes < 3 or counts.meshes > 35 or counts.surfaces < 3 or counts.materials < 2:
            push_error("VEHICLE_GLB_ART_CONTENT_OUT_OF_BUDGET: %s %s (mesh nodes must be 3..35)" % [path, counts])
            root.queue_free()
            quit(1)
            return
        print("VEHICLE_GLB_OK: %s | meshes=%d surfaces=%d materials=%d" % [path, counts.meshes, counts.surfaces, counts.materials])
        root.free()
    print("ALL_FOUR_TRIKE_GLB_VALIDATED")
    quit(0)

func _inspect(node: Node, counts: Dictionary) -> void:
    if node is MeshInstance3D and node.mesh != null:
        counts.meshes += 1
        counts.surfaces += node.mesh.get_surface_count()
        for surface in range(node.mesh.get_surface_count()):
            if node.mesh.surface_get_material(surface) != null:
                counts.materials += 1
    for child in node.get_children():
        _inspect(child, counts)
