extends RefCounted
class_name TrikeVisualQualityPass

# A lightweight art pass for Godot Compatibility / Android 9.
# Meshes and materials are shared per circuit; no real-time GI or SSAO required.

static func build(parent: Node3D, track_id: int, samples: Array[Vector3]) -> void:
    if samples.size() < 8:
        return
    var palette := _palette(track_id)
    var wall_materials: Array[StandardMaterial3D] = []
    for color in palette:
        wall_materials.append(_painted_plaster(color))
    var roof := _mat(Color(0.24, 0.105, 0.075), 0.9)
    var trim := _mat(Color(0.91, 0.80, 0.62), 0.72)
    var glass := _mat(Color(0.035, 0.105, 0.15), 0.18, 0.24)
    var wood := _mat(Color(0.20, 0.085, 0.035), 0.82)
    var iron := _mat(Color(0.075, 0.09, 0.105), 0.42, 0.72)
    var leaf := _mat(Color(0.075, 0.29, 0.12), 0.92)
    var palm_leaf := _mat(Color(0.12, 0.38, 0.16), 0.9)
    var trunk := _mat(Color(0.31, 0.18, 0.09), 0.96)
    var lamp_glow := _mat(Color(1.0, 0.72, 0.36), 0.25)
    lamp_glow.emission_enabled = true
    lamp_glow.emission = Color(1.0, 0.42, 0.12) * (0.35 if track_id == 5 else 0.08)

    # The Habana / Trinidad / Camagüey streets receive layered colonial facades.
    if track_id in [0, 1, 4, 5]:
        _add_colonial_street(parent, samples, wall_materials, roof, trim, glass, wood, iron, track_id)
    # Tropical trees and palms use curved tapered mesh fronds, not cone placeholders.
    _add_tropical_vegetation(parent, samples, trunk, leaf, palm_leaf, track_id)
    _add_street_furniture(parent, samples, iron, trim, lamp_glow, track_id)
    if track_id == 0:
        _add_havana_capitol_silhouette(parent, samples, trim, roof, glass)
    elif track_id == 3:
        _add_vinales_mogotes(parent, samples, leaf, trunk)
    elif track_id in [2, 6]:
        _add_caribbean_waterfront(parent, samples, track_id, trim, palm_leaf)


static func _palette(track_id: int) -> Array[Color]:
    if track_id == 1:
        return [Color("#e9c58c"), Color("#d77a51"), Color("#e6d9b8"), Color("#9bb9a2"), Color("#c9a0a0")]
    if track_id == 4:
        return [Color("#e7bd83"), Color("#d66c4b"), Color("#7eabb0"), Color("#e9dfc3"), Color("#a8b889")]
    if track_id == 5:
        return [Color("#b36b49"), Color("#9b6550"), Color("#536b7e"), Color("#d6a56d")]
    return [Color("#e7b979"), Color("#d76f52"), Color("#7fb0b5"), Color("#e8dfc4"), Color("#a7b98b"), Color("#cf9a72")]


static func _mat(color: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.roughness = rough
    m.metallic = metal
    return m


static func _painted_plaster(color: Color) -> StandardMaterial3D:
    var m := _mat(color, 0.88)
    # Deterministic 256px plaster texture: subtle grain and sun-faded variation.
    var image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
    for y in range(256):
        for x in range(256):
            var n := float((x * 31 + y * 17 + x * y * 7) % 29) / 29.0
            var v := 0.91 + n * 0.10
            image.set_pixel(x, y, Color(v, v, v, 1.0))
    m.albedo_texture = ImageTexture.create_from_image(image)
    m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    m.uv1_scale = Vector3(2.0, 2.0, 1.0)
    return m


static func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, rotation_y: float = 0.0) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.material_override = material
    node.position = pos
    node.rotation.y = rotation_y
    parent.add_child(node)
    return node


static func _cylinder(parent: Node3D, pos: Vector3, top: float, bottom: float, height: float, material: Material, sides: int = 12) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = top
    mesh.bottom_radius = bottom
    mesh.height = height
    mesh.radial_segments = sides
    node.mesh = mesh
    node.material_override = material
    node.position = pos
    parent.add_child(node)
    return node


static func _add_colonial_street(parent: Node3D, samples: Array[Vector3], walls: Array[StandardMaterial3D], roof: Material, trim: Material, glass: Material, wood: Material, iron: Material, track_id: int) -> void:
    var colonial_asset := load("res://assets/environment/havana_colonial_townhouse.glb") as PackedScene
    var count := samples.size()
    for i in range(8, count, 22):
        var p := samples[i]
        var tangent := (samples[(i + 2) % count] - samples[(i - 2 + count) % count]).normalized()
        var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
        for sign in [-1.0, 1.0]:
            var center: Vector3 = p + side * sign * 23.0
            var yaw := atan2(-tangent.x, -tangent.z)
            if colonial_asset != null and i % 44 == 8:
                var colonial_house := colonial_asset.instantiate() as Node3D
                if colonial_house != null:
                    colonial_house.name = "TRIKE_GLB_ColonialHouse"
                    colonial_house.position = center + side * sign * 12.0
                    colonial_house.rotation.y = yaw
                    parent.add_child(colonial_house)
            var width := 7.0 + float(i % 3)
            var depth := 5.2
            var height := 8.2 + float(i % 4)
            var wall := _box(parent, center + Vector3.UP * height * 0.5, Vector3(width, height, depth), walls[int(i / 22 + (sign + 1.0) * 2.0) % walls.size()], yaw)
            # Cornice, parapet and roof cap break the flat block silhouette.
            _box(parent, center + Vector3.UP * (height - 0.22), Vector3(width + 0.34, 0.30, depth + 0.34), trim, yaw)
            _box(parent, center + Vector3.UP * (height + 0.12), Vector3(width + 0.10, 0.20, depth + 0.10), roof, yaw)
            # Two-storey repeated window bays with recessed glass and wood shutters.
            for floor in range(2):
                for bay in range(3):
                    var local_x := (float(bay) - 1.0) * width * 0.29
                    var local_y := 1.75 + float(floor) * 2.85
                    var local := Vector3(local_x, local_y, depth * 0.505)
                    var window_pos: Vector3 = center + Basis(Vector3.UP, yaw) * local
                    _box(parent, window_pos, Vector3(0.92, 1.35, 0.12), glass, yaw)
                    for shutter_side in [-1.0, 1.0]:
                        var shutter_pos: Vector3 = window_pos + Basis(Vector3.UP, yaw) * Vector3(shutter_side * 0.57, 0.0, 0.02)
                        _box(parent, shutter_pos, Vector3(0.16, 1.43, 0.18), wood, yaw)
                    _box(parent, window_pos + Basis(Vector3.UP, yaw) * Vector3(0.0, -0.78, 0.08), Vector3(1.35, 0.12, 0.38), trim, yaw)
            # Balconies with an iron balustrade and vertical balusters.
            if i % 44 == 8:
                var balcony_center: Vector3 = center + Basis(Vector3.UP, yaw) * Vector3(0.0, 3.1, depth * 0.61)
                _box(parent, balcony_center, Vector3(width * 0.72, 0.16, 0.92), trim, yaw)
                _box(parent, balcony_center + Basis(Vector3.UP, yaw) * Vector3(0.0, 0.52, 0.42), Vector3(width * 0.72, 0.075, 0.075), iron, yaw)
                for baluster in range(7):
                    var bx := (float(baluster) - 3.0) * width * 0.095
                    var bpos: Vector3 = balcony_center + Basis(Vector3.UP, yaw) * Vector3(bx, 0.27, 0.42)
                    _cylinder(parent, bpos, 0.025, 0.025, 0.50, iron, 6)
            # Arched arcade piers and shop awning on selected blocks.
            if i % 44 == 30:
                for pier_x in [-width * 0.36, width * 0.36]:
                    _box(parent, center + Basis(Vector3.UP, yaw) * Vector3(pier_x, 1.55, depth * 0.55), Vector3(0.30, 3.1, 0.36), trim, yaw)
                var awning := _mat(Color("#d34e3e") if sign < 0.0 else Color("#e4bd69"), 0.72)
                _box(parent, center + Basis(Vector3.UP, yaw) * Vector3(0.0, 3.25, depth * 0.70), Vector3(width * 0.78, 0.16, 1.1), awning, yaw)


static func _add_tropical_vegetation(parent: Node3D, samples: Array[Vector3], trunk: Material, leaf: Material, palm_leaf: Material, track_id: int) -> void:
    var count := samples.size()
    var step := 17 if track_id in [0, 1, 4, 5] else 11
    for i in range(5, count, step):
        var p := samples[i]
        var tangent := (samples[(i + 1) % count] - samples[(i - 1 + count) % count]).normalized()
        var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
        for sign in [-1.0, 1.0]:
            var root: Vector3 = p + side * sign * (31.0 + float(i % 5))
            if track_id in [0, 2, 6]:
                _palm_tree(parent, root, trunk, palm_leaf, float(i) * 0.31)
            else:
                _shade_tree(parent, root, trunk, leaf, float(i) * 0.21)


static func _palm_tree(parent: Node3D, root: Vector3, trunk: Material, foliage: Material, phase: float) -> void:
    var palm_asset := load("res://assets/environment/palm_cuban_game_ready.glb") as PackedScene
    if palm_asset != null:
        var palm_model := palm_asset.instantiate() as Node3D
        if palm_model != null:
            palm_model.name = "TRIKE_GLB_Palm"
            palm_model.position = root
            palm_model.rotation.y = phase
            parent.add_child(palm_model)
            return
    _cylinder(parent, root + Vector3.UP * 3.2, 0.13, 0.28, 6.4, trunk, 9)
    var crown := root + Vector3.UP * 6.2
    for frond in range(8):
        var angle := float(frond) * TAU / 8.0 + phase
        var direction := Vector3(cos(angle), -0.20 - float(frond % 3) * 0.04, sin(angle))
        var mesh := _curved_frond(4.2, 0.42)
        var node := MeshInstance3D.new()
        node.mesh = mesh
        node.material_override = foliage
        node.position = crown
        node.rotation.y = -angle
        parent.add_child(node)


static func _curved_frond(length: float, width: float) -> ArrayMesh:
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var segments := 8
    for i in range(segments):
        var t0 := float(i) / segments
        var t1 := float(i + 1) / segments
        var y0 := -0.15 - t0 * t0 * 1.15
        var y1 := -0.15 - t1 * t1 * 1.15
        var w0 := width * (1.0 - t0) + 0.025
        var w1 := width * (1.0 - t1) + 0.012
        var a := Vector3(t0 * length, y0, -w0)
        var b := Vector3(t0 * length, y0, w0)
        var c := Vector3(t1 * length, y1, -w1)
        var d := Vector3(t1 * length, y1, w1)
        st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
        st.add_vertex(c); st.add_vertex(b); st.add_vertex(d)
    st.generate_normals()
    return st.commit()


static func _shade_tree(parent: Node3D, root: Vector3, trunk: Material, foliage: Material, phase: float) -> void:
    _cylinder(parent, root + Vector3.UP * 2.3, 0.12, 0.23, 4.6, trunk, 8)
    for cluster in range(5):
        var angle := float(cluster) * TAU / 5.0 + phase
        var offset := Vector3(cos(angle) * 1.1, 4.2 + float(cluster % 2) * 0.45, sin(angle) * 1.1)
        var crown := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 1.35
        sphere.height = 2.1
        sphere.radial_segments = 8
        sphere.rings = 5
        crown.mesh = sphere
        crown.material_override = foliage
        crown.position = root + offset
        parent.add_child(crown)


static func _add_street_furniture(parent: Node3D, samples: Array[Vector3], iron: Material, stone: Material, lamp_glow: Material, track_id: int) -> void:
    for i in range(4, samples.size(), 29):
        var p := samples[i]
        var tangent := (samples[(i + 1) % samples.size()] - samples[(i - 1 + samples.size()) % samples.size()]).normalized()
        var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
        for sign in [-1.0, 1.0]:
            var base: Vector3 = p + side * sign * 10.0
            _cylinder(parent, base + Vector3.UP * 2.2, 0.055, 0.085, 4.4, iron, 8)
            _box(parent, base + Vector3.UP * 4.38, Vector3(0.52, 0.10, 0.52), iron)
            var globe := MeshInstance3D.new()
            var sphere := SphereMesh.new()
            sphere.radius = 0.20
            sphere.height = 0.40
            globe.mesh = sphere
            globe.material_override = lamp_glow
            globe.position = base + Vector3.UP * 4.72
            parent.add_child(globe)
            if i % 58 == 4:
                _box(parent, base + Vector3(0.0, 0.48, 2.1), Vector3(2.1, 0.14, 0.52), stone)
                for leg_x in [-0.78, 0.78]:
                    _box(parent, base + Vector3(leg_x, 0.22, 2.1), Vector3(0.12, 0.44, 0.12), iron)


static func _add_havana_capitol_silhouette(parent: Node3D, samples: Array[Vector3], trim: Material, roof: Material, glass: Material) -> void:
    var center: Vector3 = samples[int(samples.size() * 0.37)] + Vector3(0.0, 0.0, -46.0)
    var capitolio_asset := load("res://assets/environment/havana_capitol_landmark_stylized.glb") as PackedScene
    if capitolio_asset != null:
        var capitolio_model := capitolio_asset.instantiate() as Node3D
        if capitolio_model != null:
            capitolio_model.name = "TRIKE_GLB_Capitolio"
            capitolio_model.position = center
            capitolio_model.scale = Vector3.ONE * 0.72
            parent.add_child(capitolio_model)
            return
    # Procedural fallback when the generated GLB is unavailable.
    _box(parent, center + Vector3.UP * 5.0, Vector3(18.0, 10.0, 11.0), trim)
    for i in range(8):
        var x := (float(i) - 3.5) * 2.0
        _cylinder(parent, center + Vector3(x, 5.0, 5.7), 0.24, 0.32, 10.0, roof, 10)
    var drum := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 3.6
    cylinder.bottom_radius = 4.2
    cylinder.height = 2.2
    cylinder.radial_segments = 24
    drum.mesh = cylinder
    drum.material_override = trim
    drum.position = center + Vector3.UP * 11.0
    parent.add_child(drum)
    var dome := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 5.0
    sphere.height = 7.0
    sphere.radial_segments = 24
    sphere.rings = 12
    dome.mesh = sphere
    dome.material_override = roof
    dome.position = center + Vector3.UP * 14.8
    dome.scale = Vector3(1.0, 0.82, 1.0)
    parent.add_child(dome)
    _cylinder(parent, center + Vector3.UP * 19.0, 0.16, 0.28, 1.8, trim, 12)


static func _add_vinales_mogotes(parent: Node3D, samples: Array[Vector3], green: Material, rock: Material) -> void:
    var mogote_asset := load("res://assets/environment/vinales_mogote_environment.glb") as PackedScene
    if mogote_asset != null:
        for i in range(3, samples.size(), 31):
            var p := samples[i]
            var tangent := (samples[(i + 1) % samples.size()] - samples[(i - 1 + samples.size()) % samples.size()]).normalized()
            var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
            var mogote_model := mogote_asset.instantiate() as Node3D
            if mogote_model != null:
                mogote_model.name = "TRIKE_GLB_VinalesMogote"
                mogote_model.position = p + side * (47.0 if (i / 31) % 2 == 0 else -47.0)
                mogote_model.scale = Vector3.ONE * 1.55
                parent.add_child(mogote_model)
        return
    for i in range(3, samples.size(), 31):
        var p := samples[i]
        var tangent := (samples[(i + 1) % samples.size()] - samples[(i - 1 + samples.size()) % samples.size()]).normalized()
        var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
        for sign in [-1.0, 1.0]:
            var hill := MeshInstance3D.new()
            var mesh := SphereMesh.new()
            mesh.radius = 11.0 + float(i % 4)
            mesh.height = 25.0 + float(i % 5)
            mesh.radial_segments = 16
            mesh.rings = 8
            hill.mesh = mesh
            hill.material_override = rock
            hill.position = p + side * sign * 47.0 + Vector3.UP * 8.0
            hill.scale = Vector3(1.0, 1.35, 0.88)
            parent.add_child(hill)
            var cap := MeshInstance3D.new()
            var cap_mesh := SphereMesh.new()
            cap_mesh.radius = 8.5
            cap_mesh.height = 4.5
            cap_mesh.radial_segments = 12
            cap.mesh = cap_mesh
            cap.material_override = green
            cap.position = hill.position + Vector3.UP * 10.0
            parent.add_child(cap)


static func _add_caribbean_waterfront(parent: Node3D, samples: Array[Vector3], track_id: int, sand: Material, palm: Material) -> void:
    var sea_material := _mat(Color("#087c9b"), 0.19, 0.22)
    sea_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    sea_material.albedo_color.a = 0.92
    var sea := MeshInstance3D.new()
    var sea_mesh := PlaneMesh.new()
    sea_mesh.size = Vector2(240.0, 180.0)
    sea.mesh = sea_mesh
    sea.material_override = sea_material
    sea.position = Vector3(108.0, -0.52, 0.0)
    parent.add_child(sea)
    _box(parent, Vector3(78.0, -0.34, 0.0), Vector3(210.0, 0.12, 26.0), sand)
