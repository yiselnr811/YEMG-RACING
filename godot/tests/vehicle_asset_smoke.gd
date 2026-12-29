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
        var counts := {"meshes": 0, "surfaces": 0, "materials": 0, "base_color": 0, "normal": 0, "roughness": 0, "hi_res_base": 0, "hi_res_normal": 0, "hi_res_roughness": 0}
        _inspect(root, counts)
        if counts.meshes < 3 or counts.meshes > 35 or counts.surfaces < 3 or counts.materials < 2:
            push_error("VEHICLE_GLB_ART_CONTENT_OUT_OF_BUDGET: %s %s (mesh nodes must be 3..35)" % [path, counts])
            root.queue_free()
            quit(1)
            return
        if counts.base_color < 1 or counts.normal < 1 or counts.roughness < 1 or counts.hi_res_base < 1 or counts.hi_res_normal < 1 or counts.hi_res_roughness < 1:
            push_error("VEHICLE_GLB_PBR_MAPS_MISSING: %s %s" % [path, counts])
            root.queue_free()
            quit(1)
            return
        print("VEHICLE_GLB_OK: %s | meshes=%d surfaces=%d materials=%d PBR(base=%d normal=%d roughness=%d)" % [path, counts.meshes, counts.surfaces, counts.materials, counts.base_color, counts.normal, counts.roughness])
        root.free()
    print("ALL_FOUR_TRIKE_GLB_PBR_VALIDATED")
    quit(0)

func _inspect(node: Node, counts: Dictionary) -> void:
    if node is MeshInstance3D and node.mesh != null:
        counts.meshes += 1
        counts.surfaces += node.mesh.get_surface_count()
        for surface in range(node.mesh.get_surface_count()):
            var material: Material = node.mesh.surface_get_material(surface)
            if material is StandardMaterial3D:
                counts.materials += 1
                var standard := material as StandardMaterial3D
                if standard.albedo_texture != null:
                    counts.base_color += 1
                    if standard.albedo_texture.get_width() >= 512 and standard.albedo_texture.get_height() >= 512:
                        counts.hi_res_base += 1
                if standard.normal_enabled and standard.normal_texture != null:
                    counts.normal += 1
                    if standard.normal_texture.get_width() >= 512 and standard.normal_texture.get_height() >= 512:
                        counts.hi_res_normal += 1
                if standard.roughness_texture != null:
                    counts.roughness += 1
                    if standard.roughness_texture.get_width() >= 512 and standard.roughness_texture.get_height() >= 512:
                        counts.hi_res_roughness += 1
    for child in node.get_children():
        _inspect(child, counts)
