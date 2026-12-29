extends SceneTree

const ENVIRONMENT_ASSETS := [
    "res://assets/environment/palm_cuban_game_ready.glb",
    "res://assets/environment/havana_colonial_townhouse.glb",
    "res://assets/environment/havana_capitol_landmark_stylized.glb",
    "res://assets/environment/vinales_mogote_environment.glb",
    "res://assets/environment/havana_eclectic_corner_block.glb",
    "res://assets/environment/havana_art_deco_facade.glb",
    "res://assets/environment/havana_malecon_seawall.glb"
]

func _initialize() -> void:
    call_deferred("_validate_assets")

func _inspect_materials(node: Node, counts: Dictionary) -> void:
    if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
        var mesh := (node as MeshInstance3D).mesh
        for surface in range(mesh.get_surface_count()):
            var material: Material = mesh.surface_get_material(surface)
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
        _inspect_materials(child, counts)

func _count_meshes(node: Node) -> int:
    var count := 1 if node is MeshInstance3D and (node as MeshInstance3D).mesh != null else 0
    for child in node.get_children():
        count += _count_meshes(child)
    return count

func _validate_assets() -> void:
    for asset_path in ENVIRONMENT_ASSETS:
        if not ResourceLoader.exists(asset_path):
            push_error("TRIKE_ENVIRONMENT_FAIL: missing " + asset_path)
            quit(1)
            return
        var packed := load(asset_path) as PackedScene
        if packed == null:
            push_error("TRIKE_ENVIRONMENT_FAIL: not an importable PackedScene " + asset_path)
            quit(1)
            return
        var instance := packed.instantiate() as Node3D
        if instance == null:
            push_error("TRIKE_ENVIRONMENT_FAIL: root is not Node3D " + asset_path)
            quit(1)
            return
        var meshes := _count_meshes(instance)
        var counts := {"materials": 0, "base_color": 0, "normal": 0, "roughness": 0, "hi_res_base": 0, "hi_res_normal": 0, "hi_res_roughness": 0}
        _inspect_materials(instance, counts)
        if meshes < 1 or meshes > 8:
            push_error("TRIKE_ENVIRONMENT_FAIL: mesh node budget exceeded in %s (count=%d; max=8)" % [asset_path, meshes])
            quit(1)
            return
        if counts.base_color < 1 or counts.normal < 1 or counts.roughness < 1 or counts.hi_res_base < 1 or counts.hi_res_normal < 1 or counts.hi_res_roughness < 1:
            push_error("TRIKE_ENVIRONMENT_PBR_FAIL: %s maps=%s" % [asset_path, counts])
            quit(1)
            return
        print("TRIKE_ENVIRONMENT_GLB_OK: ", asset_path, " | mesh_nodes=", meshes, " | PBR=", counts)
        instance.free()
    print("ALL_FOUR_CUBAN_ENVIRONMENT_GLB_PBR_VALIDATED")
    quit(0)
