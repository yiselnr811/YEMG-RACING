extends Node3D

const VEHICLES := [
    {"id":"classic_bicitaxi","name":"BICITAXI CLÁSICO","kind":"CLASSIC_BICITAXI","propulsion":"PEDAL","speed":32.0,"accel":5.5,"handling":1.05,"mass":185.0,"color":Color(0.08,0.62,0.28),"price":0},
    {"id":"mototriciclo_cubano","name":"MOTOTRICICLO CUBANO","kind":"MOTOTRICYCLE","propulsion":"COMBUSTION","speed":72.0,"accel":13.0,"handling":0.92,"mass":310.0,"color":Color(0.92,0.72,0.08),"price":650},
    {"id":"triciclo_electrico_solar","name":"TRICICLO ELÉCTRICO SOLAR","kind":"SOLAR_ELECTRIC","propulsion":"ELECTRIC","speed":58.0,"accel":17.0,"handling":1.12,"mass":285.0,"color":Color(0.78,0.16,0.12),"price":900},
    {"id":"ecotaxi","name":"ECOTAXI","kind":"ECOTAXI","propulsion":"ELECTRIC","speed":62.0,"accel":15.0,"handling":1.08,"mass":295.0,"color":Color(0.96,0.68,0.04),"price":1100}
]

const TRACKS := [
    {"name":"NEON CITY", "points":[Vector3(-42,0,-30),Vector3(-10,0,-48),Vector3(34,0,-42),Vector3(48,0,-8),Vector3(28,0,30),Vector3(-18,0,42),Vector3(-48,0,12)],"color":Color(0.12,0.16,0.22)},
    {"name":"DESERT RUN", "points":[Vector3(-60,0,-12),Vector3(-35,0,-38),Vector3(10,0,-34),Vector3(48,0,-12),Vector3(58,0,22),Vector3(18,0,44),Vector3(-30,0,32)],"color":Color(0.48,0.35,0.20)},
    {"name":"COASTLINE", "points":[Vector3(-50,0.5,-40),Vector3(-12,1.5,-48),Vector3(32,0.8,-24),Vector3(48,0.2,8),Vector3(24,1.2,42),Vector3(-12,0.4,48),Vector3(-48,0.6,16)],"color":Color(0.18,0.30,0.28)},
    {"name":"MOUNTAIN PASS", "points":[Vector3(-42,2,42),Vector3(-50,5,10),Vector3(-28,12,-26),Vector3(0,18,-42),Vector3(24,10,-18),Vector3(48,4,10),Vector3(26,7,38)],"color":Color(0.20,0.28,0.18)},
    {"name":"PRO CIRCUIT", "points":[Vector3(-42,0,-32),Vector3(38,0,-32),Vector3(42,0,-8),Vector3(20,0,0),Vector3(42,0,18),Vector3(38,0,38),Vector3(-42,0,38),Vector3(-48,0,8)],"color":Color(0.16,0.18,0.20)},
    {"name":"RAIN NIGHT", "points":[Vector3(-48,0,-28),Vector3(-8,0,-48),Vector3(38,0,-30),Vector3(48,0,12),Vector3(18,0,46),Vector3(-30,0,36),Vector3(-48,0,4)],"color":Color(0.09,0.12,0.18)}
]

var vehicle_index := 0
var track_index := 0
var vehicle_body: RigidBody3D
var road_root: Node3D
var speed_kmh := 0.0
var steering := 0.0
var throttle := false
var brake := false
var steer_left := false
var steer_right := false
var nitro := 100.0
var distance := 0.0
var race_time := 0.0
var hud_speed: Label
var hud_vehicle: Label
var hud_track: Label
var hud_nitro: Label
var hud_telemetry: Label
var wheel_nodes: Array[MeshInstance3D] = []
var wheel_data: Array[Dictionary] = []
var pedal_crank: Node3D
var pedal_cadence := 0.0
var suspension_rest := 0.42
var suspension_spring := 28000.0
var suspension_damper := 3200.0
var tire_grip := 7.8
var track_samples: Array[Vector3] = []
var drift_amount := 0.0
const LAN_PORT := 24567
var lan_peer: ENetMultiplayerPeer
var lan_sync_accumulator := 0.0
var remote_racers: Dictionary = {}
var lan_status_label: Label
var yrt_wallet: YRTWallet
var hud_yrt: Label
var yrt_dialog: AcceptDialog
var lan_address_input: LineEdit
var garage_mode := false
var garage_button: Button
var garage_saved_rotation := Vector3.ZERO
var vehicle_paints: Dictionary = {}
const VEHICLE_PAINTS := [Color(0.08,0.62,0.28),Color(0.92,0.72,0.08),Color(0.78,0.16,0.12),Color(0.10,0.42,0.82),Color(0.92,0.92,0.86),Color(0.10,0.12,0.15),Color(0.62,0.22,0.68)]
const VEHICLE_PAINT_SAVE_PATH := "user://yemg_vehicle_paints_v1.json"
var battery_charge := 100.0
var lap_count := 0
var lap_elapsed := 0.0
var finish_armed := false
var race_session_id := ""
var race_records: Dictionary = {}
var best_lap_seconds := 0.0
const RACE_RECORDS_PATH := "user://yemg_racing_records_v1.json"
var upgrade_levels: Dictionary = {}
var upgrade_dialog: ConfirmationDialog
var pending_upgrade := ""
var pending_upgrade_cost := 0
var upgrade_status_label: Label
var upgrade_buttons_built := false
var upgrade_button_nodes: Dictionary = {}
const UPGRADE_SAVE_PATH := "user://yrt_vehicle_upgrades_v1.json"
const UPGRADE_TYPES := {"motor":{"name":"Motor / transmisión","base_cost":120,"speed":0.035,"accel":0.08},"brakes":{"name":"Frenos reforzados","base_cost":90,"brake":0.13},"suspension":{"name":"Suspensión","base_cost":100,"handling":0.035},"tires":{"name":"Neumáticos de agarre","base_cost":110,"grip":0.10},"battery":{"name":"Batería de mayor capacidad","base_cost":130,"capacity":20.0}}

func _ready() -> void:
    yrt_wallet = YRTWallet.new()
    yrt_wallet.load_wallet()
    _load_vehicle_upgrades()
    _load_vehicle_paints()
    _load_race_records()
    race_session_id = str(Time.get_ticks_usec())
    _create_environment()
    _build_track()
    _spawn_vehicle()
    _create_hud()
    multiplayer.peer_connected.connect(_on_peer_connected)
    multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    multiplayer.connected_to_server.connect(_on_connected_to_server)
    multiplayer.connection_failed.connect(_on_connection_failed)
    multiplayer.server_disconnected.connect(_on_server_disconnected)

func _process(delta: float) -> void:
    if garage_mode and is_instance_valid(vehicle_body):
        vehicle_body.rotate_y(delta * 0.42)
        var garage_camera := vehicle_body.get_node_or_null("Camera3D") as Camera3D
        if garage_camera:
            garage_camera.global_position = vehicle_body.global_position + Vector3(4.8,2.35,4.8)
            garage_camera.look_at(vehicle_body.global_position + Vector3(0,0.85,0),Vector3.UP)
    race_time += 0.0 if garage_mode else delta
    var spec: Dictionary = VEHICLES[vehicle_index]
    if spec.propulsion != "PEDAL" and Input.is_action_pressed("ui_accept") and nitro > 0.0 and throttle:
        nitro = maxf(0.0, nitro - 22.0 * delta)
    else:
        nitro = minf(100.0, nitro + 9.0 * delta)
    hud_speed.text = "%03d km/h" % int(speed_kmh)
    hud_vehicle.text = "%s  ·  %s" % [spec.name, _propulsion_label(spec.propulsion)]
    hud_track.text = str(TRACKS[track_index].name)
    if hud_yrt:
        hud_yrt.text = "YRT  %d" % yrt_wallet.balance
    if spec.propulsion == "PEDAL":
        hud_nitro.text = "PEDALEO"
    elif spec.propulsion == "ELECTRIC":
        var battery_max_display := 100.0 + float(_current_upgrades().get("battery",0)) * float(UPGRADE_TYPES.battery.capacity)
        hud_nitro.text = "BATERÍA %d%% · IMPULSO %d%%" % [int(100.0*battery_charge/battery_max_display),int(nitro)]
    else:
        hud_nitro.text = "IMPULSO  %d%%" % int(nitro)
    var best_text := "--" if best_lap_seconds <= 0.0 else "%.1f s" % best_lap_seconds
    hud_telemetry.text = "VUELTA %02d · %.1f s · MEJOR %s" % [lap_count + 1,lap_elapsed,best_text]

func _physics_process(delta: float) -> void:
    if not vehicle_body or garage_mode:
        return
    var spec: Dictionary = VEHICLES[vehicle_index]
    var velocity_ms := vehicle_body.linear_velocity.length()
    var upgrades := _current_upgrades()
    var speed_bonus := 1.0 + float(upgrades.get("motor",0)) * float(UPGRADE_TYPES.motor.speed)
    var max_speed_ms := float(spec.speed) * speed_bonus / 3.6
    # Enforce the per-vehicle maximum speed defined in VEHICLES (km/h).
    if velocity_ms > max_speed_ms:
        vehicle_body.linear_velocity = vehicle_body.linear_velocity.normalized() * max_speed_ms
        velocity_ms = max_speed_ms
    speed_kmh = velocity_ms * 3.6
    var steer_input := (1.0 if steer_right else 0.0) - (1.0 if steer_left else 0.0)
    steering = lerpf(steering, steer_input, minf(1.0, delta * 5.5))
    var forward := -vehicle_body.global_transform.basis.z
    var side := vehicle_body.global_transform.basis.x
    var propulsion: String = spec.propulsion
    var propulsion_multiplier := 1.0
    if propulsion == "PEDAL":
        propulsion_multiplier = 0.62
    elif propulsion == "PEDAL_ASSIST":
        propulsion_multiplier = 0.88
    elif propulsion == "ELECTRIC":
        propulsion_multiplier = 1.18
    elif propulsion == "CUSTOM":
        propulsion_multiplier = 0.78
    var throttle_force := float(spec.accel) * 1150.0 * propulsion_multiplier * (1.0 + float(upgrades.get("motor",0)) * float(UPGRADE_TYPES.motor.accel))
    if propulsion == "ELECTRIC":
        var battery_max := 100.0 + float(upgrades.get("battery",0)) * float(UPGRADE_TYPES.battery.capacity)
        battery_charge = clampf(battery_charge,0.0,battery_max)
        if throttle:
            battery_charge = maxf(0.0,battery_charge - 2.4 * delta)
        else:
            var recharge_rate := 0.62 if spec.kind == "SOLAR_ELECTRIC" else 0.22
            battery_charge = minf(battery_max,battery_charge + recharge_rate * delta)
        throttle_force *= 0.55 + 0.45 * (battery_charge / battery_max)
    if throttle:
        vehicle_body.apply_central_force(forward * throttle_force)
    if brake:
        vehicle_body.apply_central_force(-vehicle_body.linear_velocity.normalized() * (9000.0 * (1.0 + float(upgrades.get("brakes",0)) * float(UPGRADE_TYPES.brakes.brake))))
    if spec.propulsion != "PEDAL" and Input.is_action_pressed("ui_accept") and nitro > 0.0 and throttle:
        vehicle_body.apply_central_force(forward * 2400.0)
    var steer_gain := clampf(velocity_ms / 7.0, 0.0, 1.0)
    var steering_torque := 900.0 if propulsion != "PEDAL" else 680.0
    vehicle_body.apply_torque(Vector3.UP * -steering * float(spec.handling) * (1.0 + float(upgrades.get("suspension",0)) * float(UPGRADE_TYPES.suspension.handling)) * steering_torque * steer_gain)
    var lateral_speed := vehicle_body.linear_velocity.dot(side)
    drift_amount = lerpf(drift_amount, absf(steering) * steer_gain * clampf(absf(lateral_speed) / 5.5, 0.0, 1.0), delta * 3.0)
    var road_distance := _distance_to_track(vehicle_body.global_position)
    if road_distance > 7.0:
        vehicle_body.apply_central_force(-vehicle_body.linear_velocity * minf((road_distance - 7.0) * 180.0, 2200.0))
    for wheel_info in wheel_data:
        _simulate_suspension(wheel_info, delta)
    for wheel in wheel_nodes:
        wheel.rotate_x(velocity_ms * delta / 0.42)
    pedal_cadence = move_toward(pedal_cadence, 9.0 if throttle else 0.0, delta * 14.0)
    if is_instance_valid(pedal_crank):
        pedal_crank.rotate_x(pedal_cadence * delta)
    distance += velocity_ms * delta
    _update_lap_progress(delta)
    _update_camera(delta)

func _load_race_records() -> void:
    race_records.clear()
    if not FileAccess.file_exists(RACE_RECORDS_PATH):
        return
    var file := FileAccess.open(RACE_RECORDS_PATH,FileAccess.READ)
    if file == null:
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if parsed is Dictionary:
        var saved: Variant = parsed.get("records",{})
        if saved is Dictionary:
            for key in saved:
                var seconds := float(saved[key])
                if seconds > 0.0 and seconds < 86400.0:
                    race_records[str(key)] = seconds

func _save_race_records() -> void:
    var file := FileAccess.open(RACE_RECORDS_PATH,FileAccess.WRITE)
    if file == null:
        push_warning("YEMG RACING: no se pudo guardar el récord de vuelta.")
        return
    file.store_string(JSON.stringify({"version":1,"records":race_records}))

func _refresh_best_lap() -> void:
    var record_key := "%s|%s" % [str(VEHICLES[vehicle_index].id),str(TRACKS[track_index].name)]
    best_lap_seconds = float(race_records.get(record_key,0.0))

func _update_lap_progress(delta: float) -> void:
    lap_elapsed += delta
    var start_point: Vector3 = TRACKS[track_index].points[0]
    var flat_position := Vector3(vehicle_body.global_position.x,0.0,vehicle_body.global_position.z)
    var flat_start := Vector3(start_point.x,0.0,start_point.z)
    var distance_to_start := flat_position.distance_to(flat_start)
    if distance_to_start > 13.0:
        finish_armed = true
    if finish_armed and distance_to_start < 7.0 and lap_elapsed >= 35.0:
        lap_count += 1
        var completed_time := lap_elapsed
        var record_key := "%s|%s" % [str(VEHICLES[vehicle_index].id),str(TRACKS[track_index].name)]
        if best_lap_seconds <= 0.0 or completed_time < best_lap_seconds:
            best_lap_seconds = completed_time
            race_records[record_key] = best_lap_seconds
            _save_race_records()
        lap_elapsed = 0.0
        finish_armed = false
        var reward := 25 + mini(lap_count,10) * 2
        var source_id := "race:%s:%s:lap:%d" % [race_session_id,str(TRACKS[track_index].name),lap_count]
        if yrt_wallet.earn(reward,"Vuelta completada · %s" % str(TRACKS[track_index].name),source_id):
            hud_telemetry.text = "¡VUELTA %d! %.1f s · +%d YRT" % [lap_count,completed_time,reward]
            if hud_yrt:
                hud_yrt.text = "YRT  %d  ·  +%d" % [yrt_wallet.balance,reward]

func _simulate_suspension(wheel_info: Dictionary, delta: float) -> void:
    var anchor: Vector3 = wheel_info.anchor
    var wheel: MeshInstance3D = wheel_info.visual
    var body_transform := vehicle_body.global_transform
    var origin := body_transform * anchor
    var down := -body_transform.basis.y.normalized()
    var radius: float = wheel_info.radius
    var cast_length := suspension_rest + radius + 0.18
    var query := PhysicsRayQueryParameters3D.create(origin, origin + down * cast_length)
    query.exclude = [vehicle_body.get_rid()]
    query.collision_mask = 1
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    var compression := 0.0
    if not hit.is_empty():
        var hit_distance: float = origin.distance_to(hit.position)
        var spring_length := clampf(hit_distance - radius, 0.0, suspension_rest)
        compression = suspension_rest - spring_length
        var point_velocity: Vector3 = vehicle_body.get_velocity_at_position(hit.position)
        var vertical_velocity: float = point_velocity.dot(body_transform.basis.y)
        var suspension_level := int(_current_upgrades().get("suspension",0))
        var spring_bonus := 1.0 + float(suspension_level) * 0.07
        var damper_bonus := 1.0 + float(suspension_level) * 0.09
        var spring_force := maxf(0.0, compression * suspension_spring * spring_bonus - vertical_velocity * suspension_damper * damper_bonus)
        vehicle_body.apply_force(body_transform.basis.y * spring_force, hit.position - vehicle_body.global_position)
        var wheel_side := body_transform.basis.x
        var lateral_velocity: float = point_velocity.dot(wheel_side)
        var grip_level := 1.0 + float(_current_upgrades().get("tires",0)) * float(UPGRADE_TYPES.tires.grip)
        var grip_force: Vector3 = -wheel_side * lateral_velocity * tire_grip * grip_level * vehicle_body.mass * 0.25
        vehicle_body.apply_force(grip_force, hit.position - vehicle_body.global_position)
        wheel.global_position = origin + down * (spring_length + radius)
    else:
        wheel.global_position = origin + down * (suspension_rest + radius)

func _create_environment() -> void:
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.sky.sky_material = ProceduralSkyMaterial.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55,0.62,0.78)
    env.ambient_light_energy = 0.72
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure = 1.05
    env.tonemap_white = 1.15
    env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
    # Ajustes conservadores para OpenGL ES en móviles de gama media.
    env.glow_enabled = true
    env.glow_intensity = 0.55
    env.glow_strength = 0.8
    env.glow_bloom = 0.08
    env.fog_enabled = true
    env.fog_light_color = Color(0.42, 0.52, 0.66)
    env.fog_density = 0.0018
    env.fog_sky_affect = 0.25
    world_env.environment = env
    add_child(world_env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48,-32,0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    sun.shadow_bias = 0.035
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
    sun.directional_shadow_max_distance = 120.0
    sun.light_size = 0.6
    add_child(sun)
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(500,500)
    ground.mesh = plane
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.08,0.12,0.10)
    mat.roughness = 0.95
    ground.material_override = mat
    ground.position.y = -0.12
    add_child(ground)

func _build_track() -> void:
    if road_root:
        road_root.queue_free()
    road_root = Node3D.new()
    add_child(road_root)
    var control_points: Array = TRACKS[track_index].points
    var samples := _sample_closed_track(control_points, 12)
    track_samples = samples
    var blender_track_id := str(TRACKS[track_index].name).to_lower().replace(" ", "_")
    var blender_track_path := "res://assets/blender/tracks/" + blender_track_id + ".glb"
    if ResourceLoader.exists(blender_track_path):
        var imported_track := load(blender_track_path).instantiate() as Node3D
        if imported_track:
            road_root.add_child(imported_track)
            var imported_road := _find_first_mesh_instance(imported_track)
            if imported_road and imported_road.mesh:
                var imported_physics := StaticBody3D.new()
                var imported_collision := CollisionShape3D.new()
                imported_collision.shape = imported_road.mesh.create_trimesh_shape()
                imported_physics.add_child(imported_collision)
                road_root.add_child(imported_physics)
            _add_track_lights(control_points)
            _add_track_scenery(samples)
            return
    var road_mesh := _create_ribbon(samples, 14.0, 0.025)
    var road := MeshInstance3D.new()
    road.mesh = road_mesh
    var road_material := StandardMaterial3D.new()
    road_material.albedo_color = TRACKS[track_index].color
    road_material.roughness = 0.68
    road_material.metallic = 0.08
    road_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    road_material.normal_enabled = true
    road_material.normal_scale = 0.18
    road_material.detail_enabled = true
    road_material.detail_albedo = TRACKS[track_index].color.darkened(0.12)
    road_material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
    road_material.detail_blend_mode = BaseMaterial3D.DETAIL_BLEND_MODE_ADD
    road_material.detail_uv_scale = Vector3(7.0, 7.0, 1.0)
    road.material_override = road_material
    road_root.add_child(road)
    var road_physics := StaticBody3D.new()
    var road_collision := CollisionShape3D.new()
    road_collision.shape = road_mesh.create_trimesh_shape()
    road_physics.add_child(road_collision)
    road_root.add_child(road_physics)
    var center_markings := _create_ribbon(samples, 0.16, 0.13)
    var stripe := MeshInstance3D.new()
    stripe.mesh = center_markings
    var stripe_material := StandardMaterial3D.new()
    stripe_material.albedo_color = Color(0.88,0.90,0.82)
    stripe_material.emission_enabled = true
    stripe_material.emission = Color(0.25,0.28,0.20)
    stripe.material_override = stripe_material
    road_root.add_child(stripe)
    for i in range(samples.size()):
        var a: Vector3 = samples[i]
        var b: Vector3 = samples[(i+1)%samples.size()]
        road_root.add_child(_rail_segment(a,b,1.0))
        road_root.add_child(_rail_segment(a,b,-1.0))
    _add_track_lights(control_points)
    _add_track_scenery(samples)

func _find_first_mesh_instance(node: Node) -> MeshInstance3D:
    if node is MeshInstance3D:
        return node as MeshInstance3D
    for child in node.get_children():
        var found := _find_first_mesh_instance(child)
        if found:
            return found
    return null

func _sample_closed_track(points: Array, subdivisions: int) -> Array[Vector3]:
    var samples: Array[Vector3] = []
    var count := points.size()
    for index in range(count):
        var p0: Vector3 = points[(index-1+count)%count]
        var p1: Vector3 = points[index]
        var p2: Vector3 = points[(index+1)%count]
        var p3: Vector3 = points[(index+2)%count]
        for step in range(subdivisions):
            var t := float(step)/float(subdivisions)
            var t2 := t*t
            var t3 := t2*t
            var point := 0.5*((2.0*p1)+(-p0+p2)*t+(2.0*p0-5.0*p1+4.0*p2-p3)*t2+(-p0+3.0*p1-3.0*p2+p3)*t3)
            samples.append(point)
    return samples

func _create_ribbon(samples: Array[Vector3], width: float, height: float) -> ArrayMesh:
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count := samples.size()
    for index in range(count):
        var previous: Vector3 = samples[(index-1+count)%count]
        var current: Vector3 = samples[index]
        var next: Vector3 = samples[(index+1)%count]
        var tangent := (next-previous).normalized()
        var side := Vector3(tangent.z,0.0,-tangent.x).normalized()
        var left_current := current+side*(width*0.5)+Vector3(0,height,0)
        var right_current := current-side*(width*0.5)+Vector3(0,height,0)
        var left_next := next+side*(width*0.5)+Vector3(0,height,0)
        var right_next := next-side*(width*0.5)+Vector3(0,height,0)
        surface.set_uv(Vector2(float(index)/5.0,0.0))
        surface.add_vertex(left_current)
        surface.set_uv(Vector2(float(index)/5.0,1.0))
        surface.add_vertex(right_current)
        surface.set_uv(Vector2(float(index+1)/5.0,0.0))
        surface.add_vertex(left_next)
        surface.set_uv(Vector2(float(index+1)/5.0,0.0))
        surface.add_vertex(left_next)
        surface.set_uv(Vector2(float(index)/5.0,1.0))
        surface.add_vertex(right_current)
        surface.set_uv(Vector2(float(index+1)/5.0,1.0))
        surface.add_vertex(right_next)
    surface.generate_normals()
    return surface.commit()

func _rail_segment(a: Vector3,b: Vector3,side_sign: float) -> MeshInstance3D:
    var rail := MeshInstance3D.new()
    var direction := (b-a).normalized()
    var length := a.distance_to(b)
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.28,0.85,length+0.25)
    rail.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.68,0.76,0.84)
    material.metallic = 0.68
    material.roughness = 0.28
    rail.material_override = material
    var side := Vector3(direction.z,0.0,-direction.x).normalized()
    rail.position = (a+b)*0.5+side*(7.35*side_sign)+Vector3(0,0.52,0)
    rail.rotation.y = atan2(-direction.x,-direction.z)
    return rail

func _add_track_lights(points: Array) -> void:
    for p in points:
        var pole := MeshInstance3D.new()
        var mesh := CylinderMesh.new()
        mesh.top_radius = 0.08
        mesh.bottom_radius = 0.12
        mesh.height = 5.0
        pole.mesh = mesh
        var material := StandardMaterial3D.new()
        material.albedo_color = Color(0.12,0.16,0.22)
        pole.material_override = material
        pole.position = p + Vector3(-10,2.5,0)
        road_root.add_child(pole)
        var light := OmniLight3D.new()
        light.position = p + Vector3(-10,4.5,0)
        light.light_color = Color(0.18,0.75,1.0)
        light.light_energy = 2.2
        light.omni_range = 18.0
        road_root.add_child(light)


func _add_track_scenery(samples: Array[Vector3]) -> void:
    var city_mat := StandardMaterial3D.new()
    city_mat.albedo_color = Color(0.10,0.14,0.22)
    var nature_mat := StandardMaterial3D.new()
    nature_mat.albedo_color = Color(0.12,0.32,0.18)
    var neon_mat := StandardMaterial3D.new()
    neon_mat.albedo_color = Color(0.04,0.72,0.92)
    for i in range(0, samples.size(), 10):
        var p: Vector3 = samples[i]
        var q: Vector3 = samples[(i+1)%samples.size()]
        var tangent := (q-p).normalized()
        var side := Vector3(tangent.z,0.0,-tangent.x).normalized()
        for sign_side in [-1.0,1.0]:
            var pos: Vector3 = p + side*(13.0*sign_side)
            if track_index == 0 or track_index == 5:
                var building := MeshInstance3D.new()
                var mesh := BoxMesh.new()
                var h := 8.0 + float((i*7)%12)
                mesh.size = Vector3(4.0,h,4.5)
                building.mesh = mesh
                building.material_override = city_mat
                building.position = pos + Vector3(0,h*0.5,0)
                road_root.add_child(building)
                var neon := MeshInstance3D.new()
                var stripe := BoxMesh.new()
                stripe.size = Vector3(4.1,0.14,4.6)
                neon.mesh = stripe
                neon.material_override = neon_mat
                neon.position = pos + Vector3(0,h*0.72,0)
                road_root.add_child(neon)
            elif track_index == 1:
                var rock := MeshInstance3D.new()
                var sphere := SphereMesh.new()
                sphere.radius = 3.2
                sphere.height = 2.2
                rock.mesh = sphere
                rock.material_override = city_mat
                rock.position = pos + Vector3(0,0.5,0)
                rock.scale = Vector3(1.7,0.8,1.3)
                road_root.add_child(rock)
            else:
                var tree := MeshInstance3D.new()
                var cone := CylinderMesh.new()
                cone.top_radius = 0.0
                cone.bottom_radius = 1.4
                cone.height = 4.0
                tree.mesh = cone
                tree.material_override = nature_mat
                tree.position = pos + Vector3(0,2.0,0)
                road_root.add_child(tree)

func _spawn_vehicle() -> void:
    if vehicle_body:
        vehicle_body.queue_free()
    var spec: Dictionary = VEHICLES[vehicle_index]
    var selected_upgrades := _current_upgrades()
    battery_charge = 100.0 + float(selected_upgrades.get("battery",0)) * float(UPGRADE_TYPES.battery.capacity)
    _refresh_best_lap()
    vehicle_body = RigidBody3D.new()
    vehicle_body.mass = float(spec.mass)
    vehicle_body.gravity_scale = 1.0
    vehicle_body.linear_damp = 0.18 if spec.propulsion == "PEDAL" else 0.12
    vehicle_body.angular_damp = 2.2
    vehicle_body.continuous_cd = true
    wheel_nodes.clear()
    wheel_data.clear()
    pedal_crank = null
    pedal_cadence = 0.0
    add_child(vehicle_body)
    vehicle_body.position = TRACKS[track_index].points[0] + Vector3(0,0.9,5)

    var chassis_shape := CollisionShape3D.new()
    var chassis_box := BoxShape3D.new()
    chassis_box.size = Vector3(1.55,0.48,2.65)
    chassis_shape.shape = chassis_box
    chassis_shape.position = Vector3(0,0.42,-0.05)
    vehicle_body.add_child(chassis_shape)

    # Materiales PBR moderados: pintura automotriz, goma, metal y lona.
    var paint := StandardMaterial3D.new()
    paint.albedo_color = _current_vehicle_paint(spec)
    paint.metallic = 0.42
    paint.roughness = 0.30
    paint.clearcoat_enabled = true
    paint.clearcoat = 0.32
    paint.clearcoat_roughness = 0.24
    var dark := StandardMaterial3D.new()
    dark.albedo_color = Color(0.035,0.042,0.048)
    dark.roughness = 0.88
    var metal := StandardMaterial3D.new()
    metal.albedo_color = Color(0.48,0.52,0.55)
    metal.metallic = 0.82
    metal.roughness = 0.27
    var upholstery := StandardMaterial3D.new()
    upholstery.albedo_color = Color(0.075,0.085,0.09)
    upholstery.roughness = 0.94
    var canopy := StandardMaterial3D.new()
    canopy.albedo_color = spec.color.darkened(0.22)
    canopy.roughness = 0.9

    # Cada referencia tiene una silueta y carrocería propia; no se resuelve cambiando solo el color.
    var glass := StandardMaterial3D.new()
    glass.albedo_color = Color(0.18,0.34,0.40,0.48)
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    glass.roughness = 0.18
    var trim := StandardMaterial3D.new()
    trim.albedo_color = Color(0.92,0.78,0.18)
    trim.metallic = 0.32
    trim.roughness = 0.34
    # Preferir los modelos GLB creados externamente en Blender; conservar el modelo procedural como fallback.
    var blender_model_id := "classic" if spec.id == "classic_bicitaxi" else ("moto" if spec.id == "mototriciclo_cubano" else ("solar" if spec.id == "triciclo_electrico_solar" else "eco"))
    var blender_model_path := "res://assets/blender/vehicles/" + blender_model_id + ".glb"
    var using_blender_model := ResourceLoader.exists(blender_model_path)
    if using_blender_model:
        var imported_vehicle := load(blender_model_path).instantiate() as Node3D
        if imported_vehicle:
            vehicle_body.add_child(imported_vehicle)
        else:
            using_blender_model = false
    if not using_blender_model:
        match spec.kind:
            "CLASSIC_BICITAXI":
                _build_classic_bicitaxi(vehicle_body, paint, dark, metal, upholstery, canopy)
                pedal_crank = _create_pedal_crank(vehicle_body, Vector3(-0.42,0.34,0.70), metal, dark)
            "MOTOTRICYCLE":
                _build_mototriciclo(vehicle_body, paint, dark, metal, upholstery, canopy, glass, trim)
            "SOLAR_ELECTRIC":
                _build_solar_tricycle(vehicle_body, paint, dark, metal, upholstery, canopy, glass)
            "ECOTAXI":
                _build_ecotaxi(vehicle_body, paint, dark, metal, upholstery, canopy, glass, trim)
        # Tren de rodaje procedural: fallback cuando no hay GLB.
        _add_wheel(vehicle_body,Vector3(-0.78,-0.10,-0.72),0.48)
        _add_wheel(vehicle_body,Vector3(0.78,-0.10,-0.72),0.48)
        _add_wheel(vehicle_body,Vector3(0,-0.10,1.02),0.43)
        _add_fender_arch(vehicle_body,Vector3(-0.78,-0.10,-0.72),0.53,0.055,paint)
        _add_fender_arch(vehicle_body,Vector3(0.78,-0.10,-0.72),0.53,0.055,paint)
        _add_fender_arch(vehicle_body,Vector3(0,-0.10,1.02),0.48,0.052,paint)
    _apply_visible_upgrades(vehicle_body, spec, paint, dark, metal)

    var camera := Camera3D.new()
    camera.position = Vector3(0,3.8,7.0)
    camera.rotation_degrees = Vector3(-17,0,0)
    camera.fov = 76
    vehicle_body.add_child(camera)
    camera.current = true
    if garage_mode:
        vehicle_body.freeze = true
        camera.top_level = true
        camera.global_position = vehicle_body.global_position + Vector3(4.8,2.35,4.8)
        camera.look_at(vehicle_body.global_position + Vector3(0,0.85,0),Vector3.UP)




func _build_classic_bicitaxi(parent: Node3D, paint: Material, dark: Material, metal: Material, upholstery: Material, canopy: Material) -> void:
    # Chasis tubular de bicicleta con módulo de pasajeros abierto, banco doble y toldo arqueado.
    _add_rod_part(parent,Vector3(0,0.48,0.86),Vector3(0,0.96,0.12),0.052,metal)
    _add_rod_part(parent,Vector3(0,0.96,0.12),Vector3(0,0.48,-0.58),0.052,metal)
    _add_rod_part(parent,Vector3(0,0.48,-0.58),Vector3(0,0.48,0.86),0.052,metal)
    _add_rod_part(parent,Vector3(0,0.48,0.86),Vector3(0,0.38,1.42),0.045,metal)
    _add_rod_part(parent,Vector3(0,0.38,1.42),Vector3(-0.08,0.38,1.48),0.045,metal)
    # Horquilla, manillar, potencia y sillín del conductor.
    _add_rod_part(parent,Vector3(0,0.48,1.02),Vector3(0,0.12,1.02),0.045,metal)
    _add_rod_part(parent,Vector3(-0.34,1.08,0.98),Vector3(0.34,1.08,0.98),0.035,dark)
    _add_rod_part(parent,Vector3(0,1.08,0.98),Vector3(0,0.91,0.98),0.045,metal)
    _add_rounded_part(parent,Vector3(0,0.86,0.40),Vector3(0.42,0.12,0.34),upholstery)
    # Plataforma trasera y bastidor del habitáculo.
    _add_rod_part(parent,Vector3(-0.66,0.48,-0.98),Vector3(-0.66,0.48,0.62),0.052,metal)
    _add_rod_part(parent,Vector3(0.66,0.48,-0.98),Vector3(0.66,0.48,0.62),0.052,metal)
    _add_rod_part(parent,Vector3(-0.66,0.48,-0.98),Vector3(0.66,0.48,-0.98),0.052,metal)
    _add_rod_part(parent,Vector3(-0.66,0.48,0.62),Vector3(0.66,0.48,0.62),0.052,metal)
    _add_rounded_part(parent,Vector3(0,0.64,-0.18),Vector3(1.22,0.20,1.45),paint)
    _add_rounded_part(parent,Vector3(0,0.82,-0.30),Vector3(1.12,0.18,1.16),upholstery)
    # Respaldo acolchado, apoyabrazos y dos asientos diferenciados.
    _add_rounded_part(parent,Vector3(0,1.02,-0.91),Vector3(1.14,0.48,0.16),upholstery)
    for x in [-0.31,0.31]:
        _add_rounded_part(parent,Vector3(x,0.94,-0.28),Vector3(0.52,0.12,0.72),upholstery)
        _add_rod_part(parent,Vector3(x*1.85,0.82,-0.82),Vector3(x*1.85,1.05,-0.82),0.035,metal)
    # Estribos laterales, barandas y defensa trasera cromada.
    for x in [-0.76,0.76]:
        _add_rod_part(parent,Vector3(x,0.52,-0.88),Vector3(x,0.52,0.54),0.035,metal)
        _add_rod_part(parent,Vector3(x,0.52,0.54),Vector3(x,0.88,0.54),0.035,metal)
        _add_rod_part(parent,Vector3(x,0.88,0.54),Vector3(x,0.88,-0.88),0.035,metal)
        _add_rod_part(parent,Vector3(x,0.88,-0.88),Vector3(0,0.88,-0.88),0.035,metal)
        _add_rod_part(parent,Vector3(x,0.34,-0.72),Vector3(x,0.34,0.42),0.045,dark)
    _add_rod_part(parent,Vector3(-0.70,0.70,-1.08),Vector3(0.70,0.70,-1.08),0.035,metal)
    # Techo de lona abombado: cubierta elíptica y arcos transversales tubulares.
    _add_rounded_part(parent,Vector3(0,1.82,-0.18),Vector3(1.66,0.20,1.82),canopy)
    for z in [-1.00,-0.42,0.18,0.64]:
        _add_arch_part(parent,Vector3(0,1.68,z),0.78,0.30,0.035,metal)
    for x in [-0.72,0.72]:
        _add_rod_part(parent,Vector3(x,0.88,-1.02),Vector3(x,1.72,-1.02),0.038,metal)
        _add_rod_part(parent,Vector3(x,1.72,-1.02),Vector3(x,1.72,0.66),0.038,metal)
        _add_rod_part(parent,Vector3(x,1.72,0.66),Vector3(x,0.88,0.66),0.038,metal)
    # Ribetes de lona, costuras, luces y detalles mecánicos visibles.
    for z in [-0.92,-0.52,-0.12,0.28,0.60]:
        _add_rod_part(parent,Vector3(-0.70,1.90,z),Vector3(0.70,1.90,z),0.012,metal)
    _add_sphere_part(parent,Vector3(-0.23,0.92,1.20),Vector3(0.12,0.12,0.08),canopy)
    _add_sphere_part(parent,Vector3(0.23,0.92,1.20),Vector3(0.12,0.12,0.08),canopy)
    _add_rounded_part(parent,Vector3(0,0.56,-1.18),Vector3(0.72,0.18,0.12),paint)
    _add_box_part(parent,Vector3(0,0.45,1.39),Vector3(0.16,0.10,0.08),metal)
    # Cadena y transmisión del pedaleo.
    _add_rod_part(parent,Vector3(-0.43,0.34,0.70),Vector3(-0.43,0.34,-0.60),0.018,dark)
    _add_rod_part(parent,Vector3(-0.43,0.34,-0.60),Vector3(-0.43,0.34,0.70),0.018,dark)

func _add_arch_part(parent: Node3D, center: Vector3, half_width: float, rise: float, radius: float, material: Material) -> void:
    var segments := 12
    var previous := center + Vector3(-half_width,0.0,0.0)
    for index in range(1,segments+1):
        var angle := PI * float(index) / float(segments)
        var next := center + Vector3(-cos(angle)*half_width,sin(angle)*rise,0.0)
        _add_rod_part(parent,previous,next,radius,material)
        previous = next

func _build_mototriciclo(parent: Node3D, paint: Material, dark: Material, metal: Material, upholstery: Material, canopy: Material, glass: Material, trim: Material) -> void:
    # Mototriciclo de combustión: cabina frontal compacta y caja trasera cerrada.
    _add_rounded_part(parent,Vector3(0,0.78,0.86),Vector3(1.42,0.76,0.88),paint)
    _add_rounded_part(parent,Vector3(0,0.68,-0.46),Vector3(1.56,0.70,1.34),paint)
    _add_rounded_part(parent,Vector3(0,1.47,-0.02),Vector3(1.70,0.20,2.10),canopy)
    # Parabrisas inclinado y marco tubular.
    _add_rounded_part(parent,Vector3(0,1.17,0.78),Vector3(1.30,0.56,0.075),glass)
    for x in [-0.66,0.66]:
        _add_rod_part(parent,Vector3(x,0.94,0.98),Vector3(x*0.88,1.48,0.78),0.035,metal)
        _add_rod_part(parent,Vector3(x*0.88,1.48,0.78),Vector3(x,1.48,-0.92),0.035,metal)
        # Puertas, ventanillas laterales y marcos.
        _add_rounded_part(parent,Vector3(x,1.14,-0.12),Vector3(0.045,0.42,0.90),glass)
        _add_rod_part(parent,Vector3(x,0.78,0.54),Vector3(x,1.44,0.54),0.035,metal)
        _add_rod_part(parent,Vector3(x,1.44,0.54),Vector3(x,1.44,-0.82),0.035,metal)
        _add_rod_part(parent,Vector3(x,1.44,-0.82),Vector3(x,0.78,-0.82),0.035,metal)
        _add_rounded_part(parent,Vector3(x*1.18,0.90,0.96),Vector3(0.16,0.12,0.22),trim)
        # Espejos retrovisores.
        _add_rod_part(parent,Vector3(x*0.78,1.20,0.92),Vector3(x*1.10,1.42,1.04),0.022,metal)
        _add_rounded_part(parent,Vector3(x*1.10,1.44,1.04),Vector3(0.18,0.11,0.08),dark)
    # Cabina interior y banco de pasajeros.
    _add_rounded_part(parent,Vector3(0,0.94,-0.62),Vector3(1.20,0.20,0.88),upholstery)
    _add_rounded_part(parent,Vector3(0,1.12,-1.08),Vector3(1.20,0.42,0.16),upholstery)
    _add_rounded_part(parent,Vector3(0,0.42,0.30),Vector3(0.64,0.40,0.58),dark)
    # Capó, parrilla frontal, defensa y luces.
    _add_rounded_part(parent,Vector3(0,0.78,1.14),Vector3(0.76,0.34,0.42),paint)
    _add_rounded_part(parent,Vector3(0,0.62,1.30),Vector3(0.64,0.18,0.06),dark)
    _add_rod_part(parent,Vector3(-0.72,0.48,1.28),Vector3(0.72,0.48,1.28),0.045,metal)
    for x in [-0.48,0.48]:
        _add_sphere_part(parent,Vector3(x,0.92,1.20),Vector3(0.16,0.12,0.08),canopy)
        _add_sphere_part(parent,Vector3(x,0.52,-1.14),Vector3(0.12,0.10,0.06),trim)
    # Guardabarros redondeados y escape lateral visible.
    for x in [-0.82,0.82]:
        _add_fender_arch(parent,Vector3(x,0.38,-0.68),0.48,0.055,trim)
    _add_rod_part(parent,Vector3(0.82,0.34,-0.54),Vector3(0.82,0.34,-1.18),0.055,dark)
    _add_rod_part(parent,Vector3(0.82,0.34,-1.18),Vector3(0.82,0.48,-1.34),0.045,metal)
    _add_rounded_part(parent,Vector3(0,0.52,-1.20),Vector3(0.90,0.18,0.14),trim)

func _build_solar_tricycle(parent: Node3D, paint: Material, dark: Material, metal: Material, upholstery: Material, canopy: Material, glass: Material) -> void:
    # Triciclo eléctrico solar: cabina trasera abierta, frontal corto y techo fotovoltaico.
    _add_rounded_part(parent,Vector3(0,0.72,-0.34),Vector3(1.62,0.72,1.72),paint)
    _add_rounded_part(parent,Vector3(0,0.91,-0.30),Vector3(1.32,0.20,1.22),upholstery)
    _add_rounded_part(parent,Vector3(0,1.08,-1.05),Vector3(1.34,0.48,0.16),upholstery)
    for x in [-0.74,0.74]:
        _add_rod_part(parent,Vector3(x,0.48,-1.12),Vector3(x,1.20,-1.12),0.045,metal)
        _add_rod_part(parent,Vector3(x,1.20,-1.12),Vector3(x,1.20,0.48),0.045,metal)
        _add_rod_part(parent,Vector3(x,1.20,0.48),Vector3(x,0.48,0.48),0.045,metal)
        _add_rod_part(parent,Vector3(x,0.72,-0.92),Vector3(x,0.72,0.40),0.035,metal)
        _add_rounded_part(parent,Vector3(x,0.96,-0.24),Vector3(0.07,0.36,1.34),glass)
    # Frontal de conducción con parabrisas corto y controles.
    _add_rounded_part(parent,Vector3(0,0.74,0.96),Vector3(0.94,0.50,0.54),paint)
    _add_rounded_part(parent,Vector3(0,1.05,1.08),Vector3(0.86,0.28,0.06),glass)
    _add_rod_part(parent,Vector3(-0.38,1.02,0.74),Vector3(0.38,1.02,0.74),0.035,metal)
    _add_rounded_part(parent,Vector3(0,0.50,0.10),Vector3(0.70,0.40,0.62),dark)
    # Techo ligero elevado sobre soportes metálicos.
    for x in [-0.70,0.70]:
        _add_rod_part(parent,Vector3(x,1.12,-1.02),Vector3(x,1.62,-1.02),0.035,metal)
        _add_rod_part(parent,Vector3(x,1.62,-1.02),Vector3(x,1.62,0.88),0.035,metal)
        _add_rod_part(parent,Vector3(x,1.62,0.88),Vector3(x,1.12,0.88),0.035,metal)
    _add_rounded_part(parent,Vector3(0,1.66,-0.10),Vector3(1.78,0.14,2.16),canopy)
    # Panel solar oscuro con ocho celdas y separadores finos.
    var solar := StandardMaterial3D.new()
    solar.albedo_color = Color(0.025,0.075,0.16)
    solar.metallic = 0.68
    solar.roughness = 0.22
    _add_rounded_part(parent,Vector3(0,1.75,-0.10),Vector3(1.56,0.035,1.92),solar)
    for x in [-0.59,-0.20,0.20,0.59]:
        _add_rod_part(parent,Vector3(x,1.78,-1.02),Vector3(x,1.78,0.82),0.009,metal)
    for z in [-0.57,-0.10,0.37]:
        _add_rod_part(parent,Vector3(-0.76,1.78,z),Vector3(0.76,1.78,z),0.009,metal)
    # Caja de batería con tapa, respiraderos y cableado de alta tensión.
    _add_rounded_part(parent,Vector3(0,0.42,-1.18),Vector3(0.78,0.44,0.46),dark)
    for x in [-0.22,-0.07,0.08,0.23]:
        _add_rod_part(parent,Vector3(x,0.48,-1.42),Vector3(x,0.48,-1.20),0.018,metal)
    _add_rod_part(parent,Vector3(0.48,0.54,-1.12),Vector3(0.48,0.72,-0.86),0.025,canopy)
    # Guardas, luces y defensa inferior.
    for x in [-0.82,0.82]:
        _add_fender_arch(parent,Vector3(x,0.38,-0.72),0.48,0.045,trim)
    _add_rod_part(parent,Vector3(-0.70,0.42,1.22),Vector3(0.70,0.42,1.22),0.04,metal)
    for x in [-0.48,0.48]:
        _add_sphere_part(parent,Vector3(x,0.88,1.20),Vector3(0.13,0.10,0.08),canopy)

func _build_ecotaxi(parent: Node3D, paint: Material, dark: Material, metal: Material, upholstery: Material, canopy: Material, glass: Material, trim: Material) -> void:
    # Ecotaxi urbano compacto: morro aerodinámico, cabina abierta y techo ligero elevado.
    _add_rounded_part(parent,Vector3(0,0.72,0.92),Vector3(1.36,0.62,0.78),paint)
    _add_rounded_part(parent,Vector3(0,0.92,1.22),Vector3(1.08,0.30,0.12),glass)
    _add_rounded_part(parent,Vector3(0,0.70,-0.34),Vector3(1.48,0.56,1.64),paint)
    # Habitáculo con banco corrido, respaldo y apoyabrazos abiertos.
    _add_rounded_part(parent,Vector3(0,0.98,-0.30),Vector3(1.24,0.16,1.22),upholstery)
    _add_rounded_part(parent,Vector3(0,1.12,-0.92),Vector3(1.22,0.38,0.14),upholstery)
    for x in [-0.66,0.66]:
        _add_rounded_part(parent,Vector3(x,1.02,-0.28),Vector3(0.13,0.20,1.34),upholstery)
        # Bastidor curvo del techo, pilares y baranda de acceso.
        _add_rod_part(parent,Vector3(x,0.76,-1.08),Vector3(x,1.70,-1.08),0.042,metal)
        _add_rod_part(parent,Vector3(x,1.70,-1.08),Vector3(x,1.70,0.68),0.042,metal)
        _add_rod_part(parent,Vector3(x,1.70,0.68),Vector3(x,0.82,0.68),0.042,metal)
        _add_rod_part(parent,Vector3(x,0.72,-0.86),Vector3(x,0.72,0.48),0.032,trim)
        _add_rod_part(parent,Vector3(x,0.72,0.48),Vector3(x*0.88,1.02,0.48),0.032,trim)
        _add_rounded_part(parent,Vector3(x*1.24,1.34,0.92),Vector3(0.18,0.12,0.22),dark)
        _add_rod_part(parent,Vector3(x*0.80,1.20,0.92),Vector3(x*1.16,1.40,1.02),0.022,metal)
    # Techo con bordes redondeados y visera delantera.
    _add_rounded_part(parent,Vector3(0,1.76,-0.18),Vector3(1.78,0.16,2.38),canopy)
    _add_rounded_part(parent,Vector3(0,1.70,0.92),Vector3(1.42,0.12,0.48),canopy)
    # Cabina de conducción: parabrisas envolvente y tablero.
    _add_rounded_part(parent,Vector3(0,1.20,0.74),Vector3(1.10,0.48,0.075),glass)
    _add_rod_part(parent,Vector3(-0.56,0.94,0.92),Vector3(-0.48,1.46,0.70),0.032,metal)
    _add_rod_part(parent,Vector3(0.56,0.94,0.92),Vector3(0.48,1.46,0.70),0.032,metal)
    _add_rounded_part(parent,Vector3(0,0.86,0.42),Vector3(0.78,0.20,0.34),dark)
    _add_rod_part(parent,Vector3(-0.32,1.08,0.38),Vector3(0.32,1.08,0.38),0.028,metal)
    # Unidad eléctrica bajo el banco, respiraderos y puerto de carga.
    _add_rounded_part(parent,Vector3(0,0.42,-1.12),Vector3(0.78,0.38,0.42),dark)
    for x in [-0.24,-0.08,0.08,0.24]:
        _add_rod_part(parent,Vector3(x,0.42,-1.34),Vector3(x,0.42,-1.16),0.014,metal)
    _add_rounded_part(parent,Vector3(0.78,0.62,-0.86),Vector3(0.08,0.16,0.18),trim)
    # Defensa envolvente, guardabarros, luces y pilotos.
    _add_rod_part(parent,Vector3(-0.68,0.44,1.28),Vector3(0.68,0.44,1.28),0.045,metal)
    _add_rod_part(parent,Vector3(-0.68,0.44,1.28),Vector3(-0.58,0.58,1.36),0.04,metal)
    _add_rod_part(parent,Vector3(0.68,0.44,1.28),Vector3(0.58,0.58,1.36),0.04,metal)
    for x in [-0.48,0.48]:
        _add_sphere_part(parent,Vector3(x,0.88,1.22),Vector3(0.14,0.10,0.08),canopy)
        _add_sphere_part(parent,Vector3(x,0.56,-1.16),Vector3(0.11,0.10,0.06),trim)
    for x in [-0.82,0.82]:
        _add_fender_arch(parent,Vector3(x,0.38,-0.72),0.48,0.045,paint)

func _add_fender_arch(parent: Node3D, center: Vector3, radius: float, tube_radius: float, material: Material) -> void:
    var segments := 18
    for index in range(segments):
        var a0 := PI * float(index) / float(segments)
        var a1 := PI * float(index + 1) / float(segments)
        var p0 := center + Vector3(0.0, sin(a0) * radius, cos(a0) * radius)
        var p1 := center + Vector3(0.0, sin(a1) * radius, cos(a1) * radius)
        _add_rod_part(parent,p0,p1,tube_radius,material)

func _add_rounded_part(parent: Node3D, pos: Vector3, dimensions: Vector3, material: Material) -> void:
    var rounded := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.5
    sphere.height = 1.0
    sphere.radial_segments = 24
    sphere.rings = 12
    rounded.mesh = sphere
    rounded.scale = dimensions
    rounded.position = pos
    rounded.material_override = material
    parent.add_child(rounded)

func _add_rod_part(parent: Node3D, start: Vector3, finish: Vector3, radius: float, material: Material) -> void:
    var rod := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = start.distance_to(finish)
    rod.mesh = mesh
    rod.material_override = material
    rod.position = (start + finish) * 0.5
    rod.quaternion = Quaternion(Vector3.UP, (finish - start).normalized())
    parent.add_child(rod)

func _add_sphere_part(parent: Node3D, pos: Vector3, scale_value: Vector3, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    mesh_instance.mesh = mesh
    mesh_instance.scale = scale_value
    mesh_instance.material_override = material
    mesh_instance.position = pos
    parent.add_child(mesh_instance)

func _add_box_part(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    mesh_instance.material_override = material
    mesh_instance.position = pos
    parent.add_child(mesh_instance)

func _create_pedal_crank(parent: Node3D, center: Vector3, metal: Material, dark: Material) -> Node3D:
    var crank := Node3D.new()
    crank.name = "AnimatedPedalCrank"
    crank.position = center
    parent.add_child(crank)

    var axle := MeshInstance3D.new()
    var axle_mesh := CylinderMesh.new()
    axle_mesh.top_radius = 0.075
    axle_mesh.bottom_radius = 0.075
    axle_mesh.height = 0.18
    axle_mesh.radial_segments = 20
    axle.mesh = axle_mesh
    axle.material_override = metal
    axle.rotation.z = PI * 0.5
    crank.add_child(axle)

    var chainring := MeshInstance3D.new()
    var ring_mesh := CylinderMesh.new()
    ring_mesh.top_radius = 0.24
    ring_mesh.bottom_radius = 0.24
    ring_mesh.height = 0.055
    ring_mesh.radial_segments = 32
    chainring.mesh = ring_mesh
    chainring.material_override = dark
    chainring.rotation.z = PI * 0.5
    chainring.position.x = -0.11
    crank.add_child(chainring)

    for direction in [-1.0, 1.0]:
        var arm := MeshInstance3D.new()
        var arm_mesh := BoxMesh.new()
        arm_mesh.size = Vector3(0.085,0.075,0.38)
        arm.mesh = arm_mesh
        arm.material_override = metal
        arm.position.z = direction * 0.20
        crank.add_child(arm)

        var pedal := MeshInstance3D.new()
        var pedal_mesh := BoxMesh.new()
        pedal_mesh.size = Vector3(0.24,0.075,0.15)
        pedal.mesh = pedal_mesh
        pedal.material_override = dark
        pedal.position.z = direction * 0.41
        crank.add_child(pedal)
    return crank

func _add_wheel(parent: Node3D,pos: Vector3,radius: float) -> void:
    # Neumático toroidal con flancos, banda de rodadura y llanta metálica independiente.
    var wheel := MeshInstance3D.new()
    var tire := TorusMesh.new()
    tire.inner_radius = radius * 0.70
    tire.outer_radius = radius
    tire.rings = 32
    tire.ring_segments = 16
    wheel.mesh = tire
    var rubber := StandardMaterial3D.new()
    rubber.albedo_color = Color(0.025,0.029,0.034)
    rubber.roughness = 0.96
    wheel.material_override = rubber
    wheel.position = pos
    wheel.rotation_degrees.z = 90
    parent.add_child(wheel)

    var rim := MeshInstance3D.new()
    var rim_mesh := TorusMesh.new()
    rim_mesh.inner_radius = radius * 0.48
    rim_mesh.outer_radius = radius * 0.57
    rim_mesh.rings = 32
    rim_mesh.ring_segments = 12
    rim.mesh = rim_mesh
    var alloy := StandardMaterial3D.new()
    alloy.albedo_color = Color(0.62,0.66,0.69)
    alloy.metallic = 0.88
    alloy.roughness = 0.24
    rim.material_override = alloy
    rim.position = pos
    rim.rotation_degrees.z = 90
    parent.add_child(rim)

    var hub := MeshInstance3D.new()
    var hub_mesh := CylinderMesh.new()
    hub_mesh.top_radius = radius * 0.20
    hub_mesh.bottom_radius = radius * 0.20
    hub_mesh.height = 0.30
    hub_mesh.radial_segments = 24
    hub.mesh = hub_mesh
    hub.material_override = alloy
    hub.position = pos
    hub.rotation_degrees.z = 90
    parent.add_child(hub)

    # Radios visibles en ambos lados de la rueda.
    for side in [-1.0,1.0]:
        for spoke_index in range(12):
            var angle := TAU * float(spoke_index) / 12.0
            var outer := Vector3(pos.x + side*0.105, pos.y + sin(angle)*radius*0.53, pos.z + cos(angle)*radius*0.53)
            var inner := Vector3(pos.x + side*0.105, pos.y + sin(angle+0.22)*radius*0.17, pos.z + cos(angle+0.22)*radius*0.17)
            _add_rod_part(parent,inner,outer,0.012,alloy)

    wheel_nodes.append(wheel)
    wheel_data.append({"visual":wheel,"anchor":pos,"radius":radius})

func _distance_to_track(position: Vector3) -> float:
    if track_samples.is_empty():
        return 0.0
    var nearest := INF
    for point in track_samples:
        var flat_point := Vector3(point.x, position.y, point.z)
        nearest = minf(nearest, position.distance_to(flat_point))
    return nearest

func _glass_material() -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.025,0.08,0.13,0.82)
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.metallic = 0.45
    material.roughness = 0.1
    return material

func _update_camera(delta: float) -> void:
    var cam := vehicle_body.get_node_or_null("Camera3D") as Camera3D
    if cam:
        var target_z := 8.5 + speed_kmh * 0.012
        var target_y := 4.2 + speed_kmh * 0.004
        cam.position = cam.position.lerp(Vector3(0,target_y,target_z),minf(delta*2.0,1.0))
        cam.fov = lerpf(cam.fov, 78.0 + speed_kmh * 0.018, minf(delta * 2.0, 1.0))
        cam.look_at(vehicle_body.global_position + (-vehicle_body.global_transform.basis.z)*5.0,Vector3.UP)

func _create_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var top := VBoxContainer.new()
    top.position = Vector2(22,18)
    top.add_theme_constant_override("separation",4)
    layer.add_child(top)
    hud_vehicle = _hud_label("YEMG RACING 3D")
    top.add_child(hud_vehicle)
    hud_track = _hud_label("TRACK")
    top.add_child(hud_track)
    hud_yrt = _hud_label("YRT  %d" % yrt_wallet.balance)
    hud_yrt.add_theme_font_size_override("font_size", 20)
    top.add_child(hud_yrt)
    hud_speed = _hud_label("000 km/h")
    hud_speed.add_theme_font_size_override("font_size",32)
    top.add_child(hud_speed)
    hud_nitro = _hud_label("NITRO 100%")
    top.add_child(hud_nitro)
    hud_telemetry = _hud_label("DIST 0.00 km  |  TIME 00:00  |  GRIP")
    hud_telemetry.add_theme_font_size_override("font_size",14)
    top.add_child(hud_telemetry)
    var select_row := HBoxContainer.new()
    select_row.anchor_left = 0.5
    select_row.anchor_right = 0.5
    select_row.position = Vector2(-240,20)
    layer.add_child(select_row)
    _button(select_row,"◀ VEHICLE",Callable(self,"_previous_vehicle"))
    _button(select_row,"TRACK ▼",Callable(self,"_next_track"))
    _button(select_row,"VEHICLE ▶",Callable(self,"_next_vehicle"))
    _button(select_row,"YRT WALLET",Callable(self,"_show_yrt_wallet"))
    garage_button = Button.new()
    garage_button.text = "GARAGE 3D"
    garage_button.custom_minimum_size = Vector2(112,48)
    garage_button.pressed.connect(_toggle_garage)
    select_row.add_child(garage_button)
    _button(select_row,"PINTURA",Callable(self,"_cycle_vehicle_paint"))
    _button(select_row,"MEJORAS",Callable(self,"_show_upgrades"))
    yrt_dialog = AcceptDialog.new()
    yrt_dialog.title = "BILLETERA YRT · MODO LOCAL"
    yrt_dialog.dialog_text = "YRT es una moneda virtual de juego. No tiene valor monetario, no se compra ni se retira."
    layer.add_child(yrt_dialog)
    var controls := HBoxContainer.new()
    controls.anchor_left = 0.5
    controls.anchor_top = 1.0
    controls.anchor_right = 0.5
    controls.anchor_bottom = 1.0
    controls.position = Vector2(-260,-105)
    controls.add_theme_constant_override("separation",14)
    layer.add_child(controls)
    _hold_button(controls,"◀", "steer_left")
    _hold_button(controls,"BRAKE","brake")
    _hold_button(controls,"GAS","throttle")
    _hold_button(controls,"▶","steer_right")
    var nitro_btn := Button.new()
    nitro_btn.text = "NITRO"
    nitro_btn.custom_minimum_size = Vector2(100,64)
    nitro_btn.button_down.connect(func(): Input.action_press("ui_accept"))
    nitro_btn.button_up.connect(func(): Input.action_release("ui_accept"))
    controls.add_child(nitro_btn)
    _create_lan_panel(layer)

var lan_qr: TextureRect
var lan_host_address := ""

func _create_lan_panel(layer: CanvasLayer) -> void:
    var panel := PanelContainer.new()
    panel.anchor_left = 1.0
    panel.anchor_right = 1.0
    panel.position = Vector2(-312, 18)
    panel.custom_minimum_size = Vector2(290, 340)
    layer.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 5)
    panel.add_child(column)
    var title := _hud_label("LAN MULTIPLAYER · QR")
    title.add_theme_font_size_override("font_size", 16)
    column.add_child(title)
    lan_qr = TextureRect.new()
    lan_qr.set_script(load("res://addons/kenyoni/qr_code/qr_code_rect.gd"))
    lan_qr.custom_minimum_size = Vector2(150, 150)
    lan_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    lan_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    lan_qr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    lan_qr.set("data", "YEMGRACE|WAITING")
    column.add_child(lan_qr)
    var qr_hint := _hud_label("QR: IP de sala + puerto · escanea con cámara externa")
    qr_hint.add_theme_font_size_override("font_size", 11)
    column.add_child(qr_hint)
    lan_address_input = LineEdit.new()
    lan_address_input.placeholder_text = "IP del anfitrión (ej. 192.168.1.10)"
    lan_address_input.text = ""
    column.add_child(lan_address_input)
    var host_btn := Button.new()
    host_btn.text = "CREAR SALA (HOST)"
    host_btn.pressed.connect(_host_lan)
    column.add_child(host_btn)
    var join_btn := Button.new()
    join_btn.text = "UNIRSE POR IP"
    join_btn.pressed.connect(_join_lan)
    column.add_child(join_btn)
    lan_status_label = _hud_label("Estado: sin conexión")
    lan_status_label.add_theme_font_size_override("font_size", 12)
    column.add_child(lan_status_label)

func _get_wifi_ipv4() -> String:
    for address in IP.get_local_addresses():
        var value := str(address)
        if value.begins_with("192.168.") or value.begins_with("10.") or value.begins_with("172."):
            if not value.ends_with(".1") and value != "127.0.0.1":
                return value
    return ""

func _host_lan() -> void:
    _close_lan_peer()
    lan_peer = ENetMultiplayerPeer.new()
    var result := lan_peer.create_server(LAN_PORT, 8)
    if result != OK:
        lan_status_label.text = "No se pudo crear la sala: %s" % error_string(result)
        return
    multiplayer.multiplayer_peer = lan_peer
    lan_host_address = _get_wifi_ipv4()
    if lan_host_address.is_empty():
        lan_status_label.text = "Sala creada, pero no detecté IP Wi-Fi. Revisa la red."
        lan_qr.set("data", "YEMGRACE|IP_PENDING|%d" % LAN_PORT)
        return
    lan_address_input.text = lan_host_address
    lan_qr.set("data", "YEMGRACE|%s|%d" % [lan_host_address, LAN_PORT])
    lan_status_label.text = "Sala activa · %s:%d · ambos teléfonos en la misma Wi-Fi" % [lan_host_address, LAN_PORT]

func _join_lan() -> void:
    var address := lan_address_input.text.strip_edges()
    var port := LAN_PORT
    if address.begins_with("YEMGRACE|"):
        var parts := address.split("|")
        if parts.size() >= 3:
            address = parts[1].strip_edges()
            port = int(parts[2])
    if address.is_empty():
        lan_status_label.text = "Introduce IP o pega el texto escaneado del QR"
        return
    if port < 1 or port > 65535:
        lan_status_label.text = "Puerto inválido en el QR"
        return
    _close_lan_peer()
    lan_peer = ENetMultiplayerPeer.new()
    var result := lan_peer.create_client(address, port)
    if result != OK:
        lan_status_label.text = "No se pudo iniciar conexión: %s" % error_string(result)
        return
    multiplayer.multiplayer_peer = lan_peer
    lan_status_label.text = "Conectando a %s:%d…" % [address, port]

func _close_lan_peer() -> void:
    if lan_peer != null:
        lan_peer.close()
    multiplayer.multiplayer_peer = null
    for peer_id in remote_racers.keys():
        if is_instance_valid(remote_racers[peer_id]):
            remote_racers[peer_id].queue_free()
    remote_racers.clear()

func _on_peer_connected(peer_id: int) -> void:
    if multiplayer.is_server():
        lan_status_label.text = "Jugador conectado · ID %d" % peer_id

func _on_peer_disconnected(peer_id: int) -> void:
    if remote_racers.has(peer_id):
        remote_racers[peer_id].queue_free()
        remote_racers.erase(peer_id)
    if lan_status_label:
        lan_status_label.text = "Jugador %d desconectado" % peer_id

func _on_connected_to_server() -> void:
    if lan_status_label:
        lan_status_label.text = "Conectado a la sala"

func _on_connection_failed() -> void:
    if lan_status_label:
        lan_status_label.text = "Conexión fallida · verifica Wi-Fi/IP/puerto"

func _on_server_disconnected() -> void:
    _close_lan_peer()
    if lan_status_label:
        lan_status_label.text = "Anfitrión desconectado"

@rpc("any_peer", "call_remote", "unreliable")
func _submit_racer_state(position: Vector3, rotation: Vector3, model_index: int, velocity_kmh: float, peer_id: int) -> void:
    if not multiplayer.is_server():
        return
    _relay_racer_state(position, rotation, model_index, velocity_kmh, peer_id)
    _relay_racer_state.rpc(position, rotation, model_index, velocity_kmh, peer_id)

@rpc("authority", "call_remote", "unreliable")
func _relay_racer_state(position: Vector3, rotation: Vector3, model_index: int, velocity_kmh: float, peer_id: int) -> void:
    if peer_id == multiplayer.get_unique_id():
        return
    var racer: Node3D = remote_racers.get(peer_id)
    if racer == null:
        racer = _make_remote_racer(model_index)
        add_child(racer)
        remote_racers[peer_id] = racer
    racer.global_position = racer.global_position.lerp(position, 0.45)
    racer.global_rotation = rotation
    racer.set_meta("speed_kmh", velocity_kmh)

func _make_remote_racer(model_index: int) -> Node3D:
    var racer := Node3D.new()
    racer.name = "RemoteRacer_%d" % model_index
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(1.35, 1.15, 2.45)
    mesh_instance.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = VEHICLES[model_index].color
    material.metallic = 0.55
    material.roughness = 0.3
    mesh_instance.material_override = material
    racer.add_child(mesh_instance)
    return racer


func _propulsion_label(propulsion: String) -> String:
    match propulsion:
        "PEDAL":
            return "PEDALES"
        "PEDAL_ASSIST":
            return "PEDALES + ASISTENCIA ELÉCTRICA"
        "COMBUSTION":
            return "MOTOR DE COMBUSTIÓN"
        "ELECTRIC":
            return "MOTOR ELÉCTRICO"
        _:
            return "ADAPTADO"

func _hud_label(value: String) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_color_override("font_color",Color(0.45,0.98,0.88))
    label.add_theme_font_size_override("font_size",18)
    return label

func _button(parent: HBoxContainer,label: String,callback: Callable) -> void:
    var button := Button.new()
    button.text = label
    button.custom_minimum_size = Vector2(112,48)
    button.pressed.connect(callback)
    parent.add_child(button)

func _hold_button(parent: HBoxContainer,label: String,field: String) -> void:
    var button := Button.new()
    button.text = label
    button.custom_minimum_size = Vector2(86,64)
    button.button_down.connect(func(): set(field,true))
    button.button_up.connect(func(): set(field,false))
    parent.add_child(button)


func _current_vehicle_paint(spec: Dictionary) -> Color:
    var vehicle_id := str(spec.id)
    if vehicle_paints.has(vehicle_id):
        return Color.from_string(str(vehicle_paints[vehicle_id]),spec.color)
    return spec.color

func _load_vehicle_paints() -> void:
    if not FileAccess.file_exists(VEHICLE_PAINT_SAVE_PATH):
        return
    var file := FileAccess.open(VEHICLE_PAINT_SAVE_PATH,FileAccess.READ)
    if file == null:
        return
    var parsed = JSON.parse_string(file.get_as_text())
    if parsed is Dictionary:
        vehicle_paints = parsed

func _save_vehicle_paints() -> bool:
    var file := FileAccess.open(VEHICLE_PAINT_SAVE_PATH,FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(vehicle_paints))
    return file.get_error() == OK

func _cycle_vehicle_paint() -> void:
    var spec: Dictionary = VEHICLES[vehicle_index]
    var current := _current_vehicle_paint(spec)
    var next_index := 0
    var found := false
    for index in range(VEHICLE_PAINTS.size()):
        if current.is_equal_approx(VEHICLE_PAINTS[index]):
            next_index = (index+1)%VEHICLE_PAINTS.size()
            found = true
            break
    if not found:
        next_index = 0
    var previous = vehicle_paints.get(str(spec.id),"")
    vehicle_paints[str(spec.id)] = VEHICLE_PAINTS[next_index].to_html(false)
    if not _save_vehicle_paints():
        if previous == "":
            vehicle_paints.erase(str(spec.id))
        else:
            vehicle_paints[str(spec.id)] = previous
        if is_instance_valid(yrt_dialog):
            yrt_dialog.dialog_text = "No se pudo guardar el color. Comprueba el almacenamiento del dispositivo."
            yrt_dialog.popup_centered()
        return
    _spawn_vehicle()
    if is_instance_valid(yrt_dialog):
        yrt_dialog.dialog_text = "Pintura guardada para %s: %s" % [spec.name,VEHICLE_PAINTS[next_index].to_html(false).to_upper()]
        yrt_dialog.popup_centered()

func _reset_race_progress() -> void:
    lap_count = 0
    lap_elapsed = 0.0
    finish_armed = false
    distance = 0.0
    race_time = 0.0

func _previous_vehicle() -> void:
    vehicle_index = (vehicle_index - 1 + VEHICLES.size()) % VEHICLES.size()
    speed_kmh = 0.0
    _reset_race_progress()
    _spawn_vehicle()

func _next_vehicle() -> void:
    vehicle_index = (vehicle_index + 1) % VEHICLES.size()
    speed_kmh = 0.0
    _reset_race_progress()
    _spawn_vehicle()

func _next_track() -> void:
    track_index = (track_index + 1) % TRACKS.size()
    speed_kmh = 0.0
    _reset_race_progress()
    _build_track()
    _spawn_vehicle()

func _toggle_garage() -> void:
    if not is_instance_valid(vehicle_body):
        return
    garage_mode = not garage_mode
    var camera := vehicle_body.get_node_or_null("Camera3D") as Camera3D
    if garage_mode:
        garage_saved_rotation = vehicle_body.rotation
        vehicle_body.freeze = true
        vehicle_body.linear_velocity = Vector3.ZERO
        vehicle_body.angular_velocity = Vector3.ZERO
        garage_button.text = "VOLVER A CARRERA"
        if camera:
            camera.top_level = true
            camera.global_position = vehicle_body.global_position + Vector3(4.8,2.35,4.8)
            camera.current = true
            camera.look_at(vehicle_body.global_position + Vector3(0,0.85,0),Vector3.UP)
        hud_telemetry.text = "GARAGE 3D · MANTÉN EL VEHÍCULO EN VISTA"
    else:
        vehicle_body.rotation = garage_saved_rotation
        vehicle_body.freeze = false
        garage_button.text = "GARAGE 3D"
        if camera:
            camera.top_level = false
            camera.position = Vector3(0,3.8,7.0)
            camera.rotation_degrees = Vector3(-17,0,0)
            camera.look_at(Vector3(0,0.8,-5.0),Vector3.UP)

func _load_vehicle_upgrades() -> void:
    upgrade_levels.clear()
    if not FileAccess.file_exists(UPGRADE_SAVE_PATH):
        return
    var file := FileAccess.open(UPGRADE_SAVE_PATH,FileAccess.READ)
    if file == null:
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if parsed is Dictionary:
        var saved: Variant = parsed.get("vehicles",{})
        if saved is Dictionary:
            for vehicle_id in saved:
                if saved[vehicle_id] is Dictionary:
                    var clean: Dictionary = {}
                    for upgrade_id in UPGRADE_TYPES:
                        clean[upgrade_id] = clampi(int(saved[vehicle_id].get(upgrade_id,0)),0,5)
                    upgrade_levels[str(vehicle_id)] = clean

func _save_vehicle_upgrades() -> bool:
    var file := FileAccess.open(UPGRADE_SAVE_PATH,FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify({"version":1,"vehicles":upgrade_levels}))
    return file.get_error() == OK

func _current_upgrades() -> Dictionary:
    var vehicle_id: String = str(VEHICLES[vehicle_index].id)
    if not upgrade_levels.has(vehicle_id):
        upgrade_levels[vehicle_id] = {"motor":0,"brakes":0,"suspension":0,"tires":0,"battery":0}
    return upgrade_levels[vehicle_id]

func _show_upgrades() -> void:
    if upgrade_dialog == null:
        upgrade_dialog = ConfirmationDialog.new()
        upgrade_dialog.title = "TALLER · MEJORAS YRT"
        upgrade_dialog.confirmed.connect(_confirm_upgrade)
        add_child(upgrade_dialog)
    if not upgrade_buttons_built:
        var content_box := upgrade_dialog.get_vbox()
        for upgrade_id in UPGRADE_TYPES:
            var upgrade_button := Button.new()
            upgrade_button.text = str(UPGRADE_TYPES[upgrade_id].name)
            upgrade_button.pressed.connect(_select_upgrade.bind(upgrade_id))
            content_box.add_child(upgrade_button)
            upgrade_button_nodes[upgrade_id] = upgrade_button
        upgrade_buttons_built = true
    var is_electric := str(VEHICLES[vehicle_index].propulsion) == "ELECTRIC"
    if upgrade_button_nodes.has("battery"):
        upgrade_button_nodes["battery"].visible = is_electric
    var levels := _current_upgrades()
    var lines: Array[String] = ["Vehículo: %s" % str(VEHICLES[vehicle_index].name),"Saldo: %d YRT" % yrt_wallet.balance,""]
    for upgrade_id in UPGRADE_TYPES:
        if upgrade_id == "battery" and str(VEHICLES[vehicle_index].propulsion) != "ELECTRIC":
            continue
        var level := int(levels.get(upgrade_id,0))
        var info: Dictionary = UPGRADE_TYPES[upgrade_id]
        var cost := int(info.base_cost) * (level + 1)
        lines.append("%s · Nivel %d/5 · Próximo coste: %d YRT" % [str(info.name),level,cost])
    lines.append("")
    lines.append("Selecciona una categoría y luego confirma la compra.")
    upgrade_dialog.dialog_text = "\n".join(lines)
    upgrade_dialog.get_ok_button().text = "CONFIRMAR COMPRA"
    upgrade_dialog.get_cancel_button().text = "CERRAR"
    pending_upgrade = ""
    upgrade_dialog.popup_centered(Vector2i(560,500))

func _select_upgrade(upgrade_id: String) -> void:
    if not UPGRADE_TYPES.has(upgrade_id):
        return
    if upgrade_id == "battery" and str(VEHICLES[vehicle_index].propulsion) != "ELECTRIC":
        return
    var level := int(_current_upgrades().get(upgrade_id,0))
    if level >= 5:
        return
    pending_upgrade = upgrade_id
    pending_upgrade_cost = int(UPGRADE_TYPES[upgrade_id].base_cost) * (level + 1)
    if upgrade_dialog:
        upgrade_dialog.dialog_text = "%s\nNivel actual: %d/5\nNuevo nivel: %d\nCoste: %d YRT\n\nEl efecto se aplica a la conducción y se guarda en este dispositivo." % [str(UPGRADE_TYPES[upgrade_id].name),level,level+1,pending_upgrade_cost]

func _confirm_upgrade() -> void:
    if pending_upgrade.is_empty():
        return
    var levels := _current_upgrades()
    var level := int(levels.get(pending_upgrade,0))
    if level >= 5:
        return
    var cost := int(UPGRADE_TYPES[pending_upgrade].base_cost) * (level + 1)
    if yrt_wallet.balance < cost:
        upgrade_dialog.dialog_text = "Saldo insuficiente. Necesitas %d YRT." % cost
        return
    var source := "upgrade:%s:%s:%d" % [str(VEHICLES[vehicle_index].id),pending_upgrade,level+1]
    if not yrt_wallet.spend(cost,"Mejora: %s nivel %d" % [str(UPGRADE_TYPES[pending_upgrade].name),level+1],source):
        return
    levels[pending_upgrade] = level + 1
    if not _save_vehicle_upgrades():
        levels[pending_upgrade] = level
        yrt_wallet.earn(cost,"Reembolso por error al guardar mejora",source + ":refund")
        upgrade_dialog.dialog_text = "No se pudo guardar la mejora. Se reembolsó el coste."
        return
    _spawn_vehicle()
    upgrade_dialog.dialog_text = "¡Mejora instalada! Nivel %d/5 · saldo %d YRT." % [level+1,yrt_wallet.balance]
    pending_upgrade = ""

func _apply_visible_upgrades(parent: Node3D, spec: Dictionary, paint: Material, dark: Material, metal: Material) -> void:
    var levels := _current_upgrades()
    var motor_level := int(levels.get("motor",0))
    var brake_level := int(levels.get("brakes",0))
    var suspension_level := int(levels.get("suspension",0))
    var tire_level := int(levels.get("tires",0))
    if motor_level > 0:
        _add_rounded_part(parent,Vector3(0,0.56,-1.30),Vector3(0.52,0.34,0.42),dark)
        for i in range(motor_level):
            _add_rod_part(parent,Vector3(-0.25+float(i)*0.10,0.76,-1.42),Vector3(-0.25+float(i)*0.10,0.94,-1.42),0.025,metal)
    if brake_level > 0:
        for x in [-0.78,0.78]:
            _add_brake_disc(parent,Vector3(x + 0.16,0.0,-0.72),0.27,metal)
    if suspension_level > 0:
        for x in [-0.78,0.78]:
            _add_rod_part(parent,Vector3(x,0.02,-0.72),Vector3(x,0.48,-0.72),0.045,metal)
            for coil in range(mini(suspension_level + 2,7)):
                var y := 0.08 + float(coil) * 0.055
                _add_rod_part(parent,Vector3(x-0.065,y,-0.72),Vector3(x+0.065,y+0.025,-0.72),0.018,paint)
    var battery_level := int(levels.get("battery",0))
    if battery_level > 0 and str(spec.propulsion) == "ELECTRIC":
        _add_rounded_part(parent,Vector3(0,0.38,-0.30),Vector3(0.58,0.30,0.72),dark)
        for cell in range(mini(battery_level + 1,6)):
            _add_box_part(parent,Vector3(-0.22+float(cell)*0.088,0.56,-0.30),Vector3(0.055,0.035,0.50),metal)
    if tire_level > 0:
        var tire_mark := StandardMaterial3D.new()
        tire_mark.albedo_color = Color(0.38,0.40,0.42)
        tire_mark.metallic = 0.35
        tire_mark.roughness = 0.72
        for wheel_pos in [Vector3(-0.78,-0.10,-0.72),Vector3(0.78,-0.10,-0.72),Vector3(0,-0.10,1.02)]:
            var band := MeshInstance3D.new()
            var band_mesh := TorusMesh.new()
            band_mesh.inner_radius = 0.33
            band_mesh.outer_radius = 0.36
            band_mesh.rings = 24
            band_mesh.ring_segments = 10
            band.mesh = band_mesh
            band.material_override = tire_mark
            band.position = wheel_pos
            band.rotation_degrees.z = 90
            parent.add_child(band)

func _add_brake_disc(parent: Node3D, center: Vector3, radius: float, material: Material) -> void:
    var disc := MeshInstance3D.new()
    var disc_mesh := CylinderMesh.new()
    disc_mesh.top_radius = radius
    disc_mesh.bottom_radius = radius
    disc_mesh.height = 0.045
    disc_mesh.radial_segments = 32
    disc.mesh = disc_mesh
    disc.material_override = material
    disc.position = center
    disc.rotation_degrees.z = 90
    parent.add_child(disc)

func _show_yrt_wallet() -> void:
    if yrt_wallet == null or yrt_dialog == null:
        return
    var lines: Array[String] = []
    lines.append("SALDO DISPONIBLE: %d YRT" % yrt_wallet.balance)
    lines.append("Moneda virtual local · sin compras ni retiros.")
    lines.append("")
    lines.append("MOVIMIENTOS RECIENTES")
    var transactions := yrt_wallet.get_recent_transactions(8)
    if transactions.is_empty():
        lines.append("Todavía no hay movimientos.")
    else:
        for entry in transactions:
            var sign := "+" if entry.get("kind") == "earn" else "-"
            lines.append("%s%d YRT · %s" % [sign, int(entry.get("amount", 0)), str(entry.get("reason", ""))])
    yrt_dialog.dialog_text = "\n".join(lines)
    yrt_dialog.popup_centered(Vector2i(520, 420))