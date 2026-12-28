extends SceneTree

const ENVIRONMENT_ASSETS := [
    "res://assets/environment/palm_cuban_game_ready.glb",
    "res://assets/environment/havana_colonial_townhouse.glb",
    "res://assets/environment/havana_capitol_landmark_stylized.glb",
    "res://assets/environment/vinales_mogote_environment.glb"
]

func _initialize() -> void:
    call_deferred("_validate_assets")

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
        if meshes < 1 or meshes > 8:
            push_error("TRIKE_ENVIRONMENT_FAIL: mesh node budget exceeded in %s (count=%d; max=8)" % [asset_path, meshes])
            quit(1)
            return
        print("TRIKE_ENVIRONMENT_GLB_OK: ", asset_path, " | mesh_nodes=", meshes)
        instance.free()
    print("ALL_FOUR_CUBAN_ENVIRONMENT_GLB_VALIDATED")
    quit(0)
