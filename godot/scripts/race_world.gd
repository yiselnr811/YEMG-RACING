extends Node3D

const VISUAL_QUALITY_PASS = preload("res://scripts/trike_visual_quality_pass.gd")
const OFFLINE_PROFILE_SCRIPT = preload("res://scripts/trike_offline_profile.gd")
const CUBA_MAP_VIEW = preload("res://scripts/cuba_map_view.gd")
const MOBILE_GRAPHICS = preload("res://scripts/trike_mobile_graphics.gd")

const VEHICLES := [
    {"name":"BICITAXI CLÁSICO", "kind":"TRIKE", "speed":78.0, "accel":12.0, "handling":1.18, "color":Color(0.62,0.06,0.035)},
    {"name":"MOTOTRICICLO CUBANO", "kind":"TRIKE", "speed":92.0, "accel":14.0, "handling":1.22, "color":Color(0.56,0.035,0.025)},
    {"name":"TRICICLO ELÉCTRICO SOLAR", "kind":"TRIKE", "speed":70.0, "accel":10.0, "handling":1.30, "color":Color(0.02,0.42,0.45)},
    {"name":"ECOTAXI CUBANO", "kind":"TRIKE", "speed":74.0, "accel":11.0, "handling":1.26, "color":Color(0.055,0.36,0.13)}
]

const TRACKS := [
    {
        "name":"LA HABANA · CENTRO HISTÓRICO / CAPITOLIO",
        "city":"La Habana",
        "points":[
            Vector3(452.71,0,62.93),Vector3(465.51,0,-45.47),Vector3(549.11,0,-32.87),
            Vector3(570.91,0,-185.37),Vector3(509.81,0,-187.97),Vector3(483.31,0,-199.77),
            Vector3(369.11,0,-203.17),Vector3(369.21,0,-215.07),Vector3(134.51,0,-210.37),
            Vector3(-41.39,0,-201.37),Vector3(-156.19,0,-190.17),Vector3(-139.99,0,-43.87),
            Vector3(-97.49,0,-41.47),Vector3(173.91,0,7.03),Vector3(203.11,0,2.53),
            Vector3(229.61,0,-7.47),Vector3(295.91,0,-49.27),Vector3(297.61,0,41.53),
            Vector3(354.21,0,45.43)
        ],
        "color":Color(0.20,0.22,0.23),
        "road_width":8.6,
        "source":"OpenStreetMap / Geofabrik Cuba OSM"
    }
]

var offline_profile
var graphics_preset := "equilibrado"
var graphics_button: Button
var economy_panel: PanelContainer
var economy_summary: Label
var economy_collection: RichTextLabel
var economy_button: Button
var vehicle_index := 0
var track_index := 0
var vehicle_body: RigidBody3D
var follow_camera: Camera3D
var road_root: Node3D
var speed_kmh := 0.0
var steering := 0.0
var nitro := 100.0
var distance := 0.0
var hud_layer: CanvasLayer
var race_time := 0.0
const MODE_NAMES := ["CARRERA LIBRE", "OFFLINE VS IA", "CONTRARRELOJ", "RETO DIARIO"]
const PAINT_PALETTE := [Color(0.05,0.22,0.95), Color(0.95,0.08,0.08), Color(0.98,0.72,0.06), Color(0.06,0.82,0.58), Color(0.86,0.88,0.94), Color(0.52,0.18,0.92), Color(0.06,0.07,0.10)]
const DAILY_REWARD_CREDITS := 100
const TIME_TRIAL_LAPS := 3
var race_mode := 0
var paint_index := 0
var credits := 0
var daily_claimed_key := ""
var daily_challenge_active := false
var profile_config := ConfigFile.new()
var profile_label: Label
var lap_count := 0
var previous_track_sample := -1
var race_started := false
var race_finished := false
var race_start_time := 0.0
var lap_start_time := 0.0
var ai_racer: Node3D
var ai_progress := 0.0
var records: Dictionary = {}
var mode_button: Button
var hud_speed: Label
var hud_vehicle: Label
var hud_track: Label
var hud_nitro: Label
var hud_telemetry: Label
var wheel_nodes: Array[Node3D] = []
var wheel_data: Array[Dictionary] = []
var external_wheel_pivots: Array[Node3D] = []
var drift_smoke_particles: Array[CPUParticles3D] = []
var brake_lamp_materials: Array[StandardMaterial3D] = []
var suspension_rest := 0.42
var suspension_spring := 28000.0
var suspension_damper := 3200.0
var tire_grip := 7.8
var track_samples: Array[Vector3] = []
var drift_amount := 0.0
const LAN_PORT := 24567
const LAN_MAX_PLAYERS := 10 # Incluye al anfitrión: 1 host + 9 clientes.
var lan_peer: ENetMultiplayerPeer
var lan_sync_accumulator := 0.0
var remote_racers: Dictionary = {}
var lan_status_label: Label
var lan_address_input: LineEdit
var wifi_direct_bridge
var lan_players_reported := 0
var lan_requested_role := ""
var lan_attempt_token := 0

func _ready() -> void:
    # Register independent multi-touch actions for direction, pedals and nitro.
    for action_name in ["yemg_steer_left", "yemg_steer_right", "yemg_throttle", "yemg_brake", "yemg_nitro"]:
        if not InputMap.has_action(action_name):
            InputMap.add_action(action_name)
    # Load the persisted mobile graphics preset before creating scene lighting.
    graphics_preset = MOBILE_GRAPHICS.load_preset()
    # Explicit mobile-safe startup: establish a visible camera before any gameplay updates.
    _create_environment()
    _apply_mobile_graphics_profile()
    _build_track()
    _spawn_vehicle()
    _load_local_records()
    offline_profile = OFFLINE_PROFILE_SCRIPT.new()
    offline_profile.load_profile()
    _create_hud()
    _setup_mobile_bridge()
    _reset_mode_session()
    if follow_camera != null:
        follow_camera.make_current()
    multiplayer.peer_connected.connect(_on_peer_connected)
    multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    multiplayer.connected_to_server.connect(_on_connected_to_server)
    multiplayer.connection_failed.connect(_on_connection_failed)
    multiplayer.server_disconnected.connect(_on_server_disconnected)

func _process(delta: float) -> void:
    race_time += delta
    if race_mode == 1 and race_started and not race_finished:
        _update_ai_racer(delta)
    if (race_mode == 2 or race_mode == 3) and race_started and not race_finished:
        _update_time_trial_progress()
    var spec: Dictionary = VEHICLES[vehicle_index]
    var nitro_active := Input.is_action_pressed("yemg_nitro")
    var throttle_active := Input.is_action_pressed("yemg_throttle")
    if nitro_active and nitro > 0.0 and throttle_active:
        nitro = maxf(0.0, nitro - 22.0 * delta)
    else:
        nitro = minf(100.0, nitro + 9.0 * delta)
    hud_speed.text = "%03d km/h" % int(speed_kmh)
    hud_vehicle.text = "%s  ·  %s" % [spec.name, spec.kind]
    hud_track.text = str(TRACKS[track_index].name)
    hud_nitro.text = "NITRO  %d%%" % int(nitro)
    var session_elapsed := maxf(0.0, Time.get_ticks_msec() / 1000.0 - race_start_time) if race_started else 0.0
    var record_key := _current_record_key()
    var best_time := float(records.get(record_key, {}).get("best_lap", 0.0))
    var mode_detail: String = MODE_NAMES[race_mode]
    if race_mode == 2 or race_mode == 3:
        mode_detail += " · VUELTA %d/%d · MEJOR %s" % [min(lap_count + 1, TIME_TRIAL_LAPS), TIME_TRIAL_LAPS, _format_time(best_time)]
        if race_finished:
            mode_detail += " · COMPLETADO"
    elif race_mode == 1:
        mode_detail += " · RIVAL IA"
    hud_telemetry.text = "%s | %.2f km | %s" % [mode_detail, distance/1000.0, _format_time(session_elapsed)]
    # Smooth remote racers between 10 Hz network snapshots instead of snapping
    # them on every packet; this reduces visible jitter on mobile Wi-Fi.
    for remote_value in remote_racers.values():
        if not is_instance_valid(remote_value):
            continue
        var remote_racer := remote_value as Node3D
        if remote_racer.has_meta("target_position"):
            var blend := minf(delta * 11.0, 1.0)
            remote_racer.global_position = remote_racer.global_position.lerp(remote_racer.get_meta("target_position"), blend)
            remote_racer.global_rotation = remote_racer.global_rotation.lerp(remote_racer.get_meta("target_rotation"), blend)
    # LAN state updates at 10 Hz to keep mobile bandwidth and frame pacing stable.
    lan_sync_accumulator += delta
    if lan_sync_accumulator >= 0.10:
        lan_sync_accumulator = 0.0
        if lan_peer != null and multiplayer.multiplayer_peer != null and not multiplayer.get_peers().is_empty():
            var local_peer_id := multiplayer.get_unique_id()
            var state_position := vehicle_body.global_position
            var state_rotation := vehicle_body.global_rotation
            if multiplayer.is_server():
                _relay_racer_state(state_position, state_rotation, vehicle_index, speed_kmh, local_peer_id)
                _relay_racer_state.rpc(state_position, state_rotation, vehicle_index, speed_kmh, local_peer_id)
            else:
                _submit_racer_state.rpc_id(1, state_position, state_rotation, vehicle_index, speed_kmh, local_peer_id)

func _physics_process(delta: float) -> void:
    if not is_instance_valid(vehicle_body):
        return
    # Recover the player instead of leaving a soft-lock after a fall or a
    # collision impulse. This is especially important on touch devices.
    # Track coordinates are local projected metres, not centred around (0, 0).
    # Recover relative to the route instead of arbitrary world-axis limits.
    var nearest_track_point := _nearest_track_point(vehicle_body.global_position)
    var route_offset := vehicle_body.global_position - nearest_track_point
    route_offset.y = 0.0
    if vehicle_body.global_position.y < -3.0 or route_offset.length() > 140.0:
        _place_vehicle_at_start()
        vehicle_body.linear_velocity = Vector3.ZERO
        vehicle_body.angular_velocity = Vector3.ZERO
        speed_kmh = 0.0
        _release_all_drive_controls()
        if follow_camera != null and is_instance_valid(follow_camera):
            follow_camera.global_position = vehicle_body.global_position + Vector3(0, 4.2, 8.5)
            follow_camera.look_at(vehicle_body.global_position + Vector3(0, 0.7, 0), Vector3.UP)
        return
    var spec: Dictionary = VEHICLES[vehicle_index]
    var velocity := vehicle_body.linear_velocity
    var forward := -vehicle_body.global_transform.basis.z
    var side := vehicle_body.global_transform.basis.x
    var forward_speed := velocity.dot(forward)
    var lateral_speed := velocity.dot(side)
    var velocity_ms := velocity.length()
    # Mobile-friendly speed cap; original 490-500 km/h made cornering unstable.
    var max_speed_ms := minf(float(spec.speed) / 3.6, 27.0)
    var left_active := Input.is_action_pressed("yemg_steer_left")
    var right_active := Input.is_action_pressed("yemg_steer_right")
    var throttle_active := Input.is_action_pressed("yemg_throttle")
    var brake_active := Input.is_action_pressed("yemg_brake")
    var nitro_active := Input.is_action_pressed("yemg_nitro")
    var steer_input := (1.0 if right_active else 0.0) - (1.0 if left_active else 0.0)
    if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
        steer_input = -1.0
    elif Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
        steer_input = 1.0
    if Input.get_connected_joypads().size() > 0:
        var pad_axis := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
        if absf(pad_axis) > 0.12:
            steer_input = pad_axis
    steering = move_toward(steering, steer_input, delta * 5.8)
    # Speed-sensitive engine curve: strong launch, progressively less wheel
    # force near top speed. Separate car/bike acceleration avoids the old
    # motorcycle launch force being unrealistically high for its mass.
    var speed_ratio := clampf(maxf(forward_speed, 0.0) / max_speed_ms, 0.0, 1.0)
    var power_curve := lerpf(1.0, 0.24, speed_ratio)
    var engine_acceleration := 9.0
    var throttle_force := vehicle_body.mass * engine_acceleration * power_curve
    if throttle_active and forward_speed < max_speed_ms:
        vehicle_body.apply_central_force(forward * throttle_force)
    if brake_active:
        var braking_deceleration := 9.0
        vehicle_body.apply_central_force(-forward * vehicle_body.mass * braking_deceleration)
    if nitro_active and nitro > 0.0 and throttle_active and forward_speed < max_speed_ms:
        vehicle_body.apply_central_force(forward * throttle_force * 0.38)
    var steer_speed_factor := clampf(absf(forward_speed) / 18.0, 0.0, 1.0)
    # Bicycle-style yaw-rate control: steering must change the vehicle heading,
    # not merely animate a steering value. This remains predictable on mobile
    # rigid-body physics and scales naturally with forward/reverse speed.
    var target_yaw_rate := _calculate_target_yaw_rate(steering, forward_speed, float(spec.handling))
    var controlled_angular_velocity := vehicle_body.angular_velocity
    controlled_angular_velocity.y = move_toward(controlled_angular_velocity.y, target_yaw_rate, delta * 3.8)
    vehicle_body.angular_velocity = controlled_angular_velocity
    # Keep bikes upright while allowing a visible, controlled lean into turns.
    var roll_angle := vehicle_body.global_basis.x.dot(Vector3.UP)
    vehicle_body.apply_torque(vehicle_body.global_basis.z * (-roll_angle * 720.0 - vehicle_body.angular_velocity.dot(vehicle_body.global_basis.z) * 110.0))
    # Tire grip fades progressively when the driver asks for too much steering
    # or activates nitro; this creates controllable understeer and drift.
    var steering_load := clampf(absf(steering) * steer_speed_factor, 0.0, 1.0)
    var grip := (7.8 - steering_load * 2.1) if not (nitro_active and nitro > 0.0) else 3.8
    # Wet night asphalt has less lateral grip, so the visual rain now changes
    # handling too; keep the reduction progressive rather than uncontrollable.
    if track_index == 5:
        grip *= 0.78
    vehicle_body.apply_central_force(-side * lateral_speed * vehicle_body.mass * grip)
    # Rolling resistance and aerodynamic drag prevent the vehicle from keeping
    # speed unrealistically when the throttle is released.
    var rolling_drag := 0.014
    if velocity_ms > 0.2:
        vehicle_body.apply_central_force(-velocity.normalized() * vehicle_body.mass * (rolling_drag + velocity_ms * velocity_ms * 0.00062))
    drift_amount = lerpf(drift_amount, steering_load * clampf(absf(lateral_speed) / 7.0, 0.0, 1.0), delta * 3.5)
    # Guide the vehicle toward the road center before it reaches the edge.
    var to_center := nearest_track_point - vehicle_body.global_position
    to_center.y = 0.0
    var road_distance := to_center.length()
    if road_distance > 5.0:
        var inward := to_center.normalized()
        var outward_speed := maxf(0.0, -velocity.dot(inward))
        vehicle_body.apply_central_force(inward * vehicle_body.mass * minf((road_distance - 5.0) * 5.0, 24.0))
        if outward_speed > 0.0:
            vehicle_body.apply_central_force(inward * vehicle_body.mass * outward_speed * 2.8)
        if road_distance > 6.0 and forward_speed > 18.0:
            vehicle_body.apply_central_force(-forward * vehicle_body.mass * 5.0)
    if velocity_ms > max_speed_ms:
        vehicle_body.linear_velocity = velocity.normalized() * max_speed_ms
        velocity_ms = max_speed_ms
    speed_kmh = velocity_ms * 3.6
    # Emit a small amount of CPU smoke only during a sustained rear-tire slide.
    # The effect is deliberately disabled at low speed and on normal cornering.
    var smoke_active: bool = false
    for smoke in drift_smoke_particles:
        if is_instance_valid(smoke):
            smoke.emitting = smoke_active
    var brake_glow := 2.2 if brake_active else 0.5
    for lamp_material in brake_lamp_materials:
        if is_instance_valid(lamp_material):
            lamp_material.emission = Color(1.0, 0.015, 0.008) * brake_glow

    for wheel_info in wheel_data:
        _simulate_suspension(wheel_info, delta)
    for wheel in wheel_nodes:
        wheel.rotate_x(velocity_ms * delta / 0.42)
    for pivot in external_wheel_pivots:
        if is_instance_valid(pivot):
            pivot.rotate_x(velocity_ms * delta / 0.40)
    distance += velocity_ms * delta
    _update_camera(delta)

func _simulate_suspension(wheel_info: Dictionary, delta: float) -> void:
    var anchor: Vector3 = wheel_info.anchor
    var wheel: Node3D = wheel_info.visual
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
        # RigidBody3D exposes linear/angular velocity, while the local-position helper belongs to PhysicsDirectBodyState3D.
        # Compute the contact-point velocity directly to avoid calling a non-existent RigidBody3D method.
        var contact_offset: Vector3 = hit.position - vehicle_body.global_position
        var point_velocity: Vector3 = vehicle_body.linear_velocity + vehicle_body.angular_velocity.cross(contact_offset)
        var vertical_velocity: float = point_velocity.dot(body_transform.basis.y)
        var spring_force := maxf(0.0, compression * suspension_spring - vertical_velocity * suspension_damper)
        vehicle_body.apply_force(body_transform.basis.y * spring_force, hit.position - vehicle_body.global_position)
        var wheel_side := body_transform.basis.x
        var lateral_velocity: float = point_velocity.dot(wheel_side)
        var grip_force: Vector3 = -wheel_side * lateral_velocity * tire_grip * vehicle_body.mass * 0.25
        vehicle_body.apply_force(grip_force, hit.position - vehicle_body.global_position)
        wheel.global_position = origin + down * (spring_length + radius)
    else:
        wheel.global_position = origin + down * (suspension_rest + radius)
    # Front wheels visibly steer with the same input used by the physics.
    # Rear wheels remain aligned; this is particularly noticeable in cockpit-
    # height chase views and helps players read the vehicle's direction.
    var is_front_axle := float(anchor.z) > 0.05
    var steer_angle := steering * deg_to_rad(25.0) if is_front_axle else 0.0
    wheel.rotation.y = steer_angle

func _cycle_graphics_quality() -> void:
    var current_index := MOBILE_GRAPHICS.PRESET_ORDER.find(graphics_preset)
    graphics_preset = MOBILE_GRAPHICS.PRESET_ORDER[(current_index + 1) % MOBILE_GRAPHICS.PRESET_ORDER.size()]
    MOBILE_GRAPHICS.save_preset(graphics_preset)
    _apply_mobile_graphics_profile()
    if is_instance_valid(graphics_button):
        graphics_button.text = "GRÁFICOS · " + str(MOBILE_GRAPHICS.get_preset(graphics_preset).label)


func _apply_mobile_graphics_profile() -> void:
    var world_env := get_node_or_null("TRIKEWorldEnvironment") as WorldEnvironment
    var sun := get_node_or_null("TRIKEDirectionalSun") as DirectionalLight3D
    MOBILE_GRAPHICS.apply(world_env, sun, graphics_preset)
    var preset: Dictionary = MOBILE_GRAPHICS.get_preset(graphics_preset)
    var rain := get_node_or_null("NightCircuitRain") as CPUParticles3D
    if rain != null:
        rain.amount = int(preset.rain_amount)


func _create_environment() -> void:
    # Godot Compatibility renderer on Android: avoid advanced post-processing that
    # can cause a black frame or severe shader stalls on older mobile GPUs.
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    # A real procedural sky replaces the flat background colour. This is a
    # low-cost Compatibility-renderer setup tuned for a bright Cuban daylight look.
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color("#397fc2")
    sky_material.sky_horizon_color = Color("#b9d8ee")
    sky_material.ground_bottom_color = Color("#34402e")
    sky_material.ground_horizon_color = Color("#a8b9a0")
    sky_material.sun_angle_max = 28.0
    sky_material.sun_curve = 0.18
    sky.sky_material = sky_material
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.background_energy_multiplier = 1.0
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_color = Color(0.72, 0.78, 0.84)
    env.ambient_light_energy = 0.78
    if track_index == 5:
        env.background_color = Color(0.008, 0.014, 0.035)
        env.ambient_light_color = Color(0.16, 0.22, 0.34)
        env.ambient_light_energy = 0.48
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
    env.ssao_enabled = false
    env.ssil_enabled = false
    env.glow_enabled = false
    # A very light distance haze adds depth to the scenery without expensive
    # screen-space effects or a large GPU cost on older Android devices.
    env.fog_enabled = true
    env.fog_light_color = Color(0.48, 0.57, 0.68)
    env.fog_light_energy = 0.55
    env.fog_density = 0.0008
    env.fog_sun_scatter = 0.08
    world_env.name = "TRIKEWorldEnvironment"
    world_env.environment = env
    add_child(world_env)
    var sun := DirectionalLight3D.new()
    sun.name = "TRIKEDirectionalSun"
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.1 if track_index != 5 else 0.22
    sun.light_color = Color(0.72, 0.80, 1.0) if track_index == 5 else Color(1.0, 0.94, 0.82)
    # Restrained directional shadows improve contact and vehicle grounding.
    # Keep the distance short to protect mobile frame rate.
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 65.0
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.shadow_blur = 1.0
    add_child(sun)
    if track_index == 5:
        # Low-cost rain streaks are confined to the night circuit.
        var rain := CPUParticles3D.new()
        rain.name = "NightCircuitRain"
        rain.amount = 180
        rain.lifetime = 1.25
        rain.emitting = true
        rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
        rain.emission_box_extents = Vector3(72.0, 0.5, 72.0)
        rain.direction = Vector3(0.08, -1.0, 0.0)
        rain.spread = 5.0
        rain.gravity = Vector3(0.0, -2.0, 0.0)
        rain.initial_velocity_min = 17.0
        rain.initial_velocity_max = 23.0
        rain.scale_amount_min = 0.018
        rain.scale_amount_max = 0.035
        rain.position = Vector3(0.0, 13.0, 0.0)
        var rain_mat := StandardMaterial3D.new()
        rain_mat.albedo_color = Color(0.48, 0.65, 0.82, 0.58)
        rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        var rain_drop := BoxMesh.new()
        rain_drop.size = Vector3(0.018, 0.42, 0.018)
        rain_drop.material = rain_mat
        rain.draw_pass_1 = rain_drop
        add_child(rain)
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(500, 500)
    ground.mesh = plane
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.08, 0.12, 0.10)
    mat.roughness = 0.95
    ground.material_override = mat
    ground.position.y = -0.12
    add_child(ground)
    # The visual floor also needs a physics surface. Without it, any vehicle
    # that leaves the generated road falls indefinitely on Android.
    var ground_body := StaticBody3D.new()
    ground_body.name = "MobileSafetyGround"
    ground_body.collision_layer = 1
    ground_body.collision_mask = 1
    var ground_collision := CollisionShape3D.new()
    var ground_plane := WorldBoundaryShape3D.new()
    ground_plane.plane = Plane(Vector3.UP, -0.12)
    ground_collision.shape = ground_plane
    ground_body.add_child(ground_collision)
    add_child(ground_body)

func _get_track_control_points() -> Array:
    # The playable Havana route is derived from mapped OSM street centerlines,
    # projected to UTM 17N around the Capitolio. The JSON keeps source metadata.
    if track_index == 0:
        var route_file := FileAccess.open("res://assets/geography/havana_centro_route.json", FileAccess.READ)
        if route_file != null:
            var parsed: Variant = JSON.parse_string(route_file.get_as_text())
            if parsed is Dictionary and parsed.has("points_local_m"):
                var result: Array = []
                for pair in parsed["points_local_m"]:
                    if pair is Array and pair.size() >= 2:
                        result.append(Vector3(float(pair[0]), 0.0, float(pair[1])))
                if result.size() >= 4:
                    return result
    return TRACKS[track_index].points

func _build_track() -> void:
    if road_root:
        road_root.queue_free()
    road_root = Node3D.new()
    add_child(road_root)
    var control_points: Array = _get_track_control_points()
    var samples := _sample_route_polyline(control_points, 8.0) if track_index == 0 else _sample_closed_track(control_points, 16)
    track_samples = samples
    _add_track_terrain(samples)
    # Layered shoulder beneath the asphalt gives the road a visible, finished edge.
    var shoulder := MeshInstance3D.new()
    shoulder.mesh = _create_ribbon(samples, 10.0, 0.005)
    var shoulder_material := StandardMaterial3D.new()
    shoulder_material.albedo_color = Color(0.025, 0.035, 0.048)
    shoulder_material.roughness = 0.92
    shoulder.material_override = shoulder_material
    road_root.add_child(shoulder)
    var road_mesh := _create_ribbon(samples, float(TRACKS[track_index].get("road_width", 8.6)), 0.025)
    var road := MeshInstance3D.new()
    road.mesh = road_mesh
    var road_material := StandardMaterial3D.new()
    road_material.albedo_color = TRACKS[track_index].color
    road_material.roughness = 0.68
    # Viñales uses a compacted Cuban rural-earth surface rather than city asphalt.
    if track_index == 3:
        road_material.albedo_color = Color("#806044")
        road_material.roughness = 0.97
        road_material.metallic = 0.0
    # Small deterministic asphalt grain texture; generated once per track and
    # kept at 128px so the mobile Compatibility renderer stays lightweight.
    var asphalt_image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
    for py in range(128):
        for px in range(128):
            var grain := float(((px * 37 + py * 71 + px * py * 13) % 31)) / 30.0
            var shade := 0.72 + grain * 0.20
            if track_index == 3:
                # Earth/gravel grain has warm, irregular tonal variation.
                var earth := 0.72 + grain * 0.28
                asphalt_image.set_pixel(px, py, Color(earth * 1.0, earth * 0.78, earth * 0.57, 1.0))
            else:
                asphalt_image.set_pixel(px, py, Color(shade, shade, shade, 1.0))
    var asphalt_texture := ImageTexture.create_from_image(asphalt_image)
    road_material.albedo_texture = asphalt_texture
    road_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
    road_material.uv1_scale = Vector3(2.8, 1.0, 2.8) if track_index == 3 else Vector3(5.0, 1.0, 5.0)
    road_material.metallic = 0.08
    # The night circuit has a damp asphalt response with restrained specular
    # highlights; no screen-space reflections are required on mobile.
    if track_index == 5:
        road_material.albedo_color = Color(0.055, 0.075, 0.105)
        road_material.roughness = 0.22
        road_material.metallic = 0.24
    road_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    road_material.normal_enabled = true
    road_material.normal_scale = 0.18
    # Avoid assigning a Color to detail_albedo (Texture2D); that runtime type error
    # aborts _ready before vehicle, camera and HUD spawn, causing a black screen.
    road_material.detail_enabled = false
    road_material.normal_enabled = false
    road.material_override = road_material
    road_root.add_child(road)
    # Use a continuous solid collision deck under the rendered ribbon.
    # Thin concave triangle meshes can be crossed at speed on mobile physics;
    # overlapping oriented boxes provide reliable wheel/chassis support.
    var road_physics := StaticBody3D.new()
    road_physics.name = "SolidRoadCollision"
    road_physics.collision_layer = 1
    road_physics.collision_mask = 1
    var asphalt_physics := PhysicsMaterial.new()
    asphalt_physics.friction = 1.15
    asphalt_physics.bounce = 0.0
    road_physics.physics_material_override = asphalt_physics
    for index in range(samples.size()):
        var a: Vector3 = samples[index]
        var b: Vector3 = samples[(index + 1) % samples.size()]
        var segment := b - a
        var segment_length := segment.length()
        if segment_length < 0.05:
            continue
        var direction := segment.normalized()
        var basis := Basis.looking_at(direction, Vector3.UP)
        var deck_shape := CollisionShape3D.new()
        var deck_box := BoxShape3D.new()
        deck_box.size = Vector3(float(TRACKS[track_index].get("road_width", 8.6)) + 0.25, 0.65, segment_length + 0.45)
        deck_shape.shape = deck_box
        deck_shape.transform = Transform3D(basis, (a + b) * 0.5 - basis.y * 0.30)
        road_physics.add_child(deck_shape)
    road_root.add_child(road_physics)
    _add_road_markings(samples)
    if track_index != 0:
        for i in range(samples.size()):
            var a: Vector3 = samples[i]
            var b: Vector3 = samples[(i+1)%samples.size()]
            road_root.add_child(_rail_segment(a,b,1.0))
            road_root.add_child(_rail_segment(a,b,-1.0))
            road_physics.add_child(_rail_collision_shape(a,b,1.0))
            road_physics.add_child(_rail_collision_shape(a,b,-1.0))
        _add_track_edge_details(samples)
    else:
        _add_havana_urban_edges(samples)
    _add_track_surface_details(samples)
    _add_track_lights(control_points)
    _add_cuban_landmarks(samples)
    VISUAL_QUALITY_PASS.build(road_root, track_index, samples)

func _add_havana_urban_edges(samples: Array[Vector3]) -> void:
    # Restrained concrete curbs instead of stadium guardrails/neon kerbs.
    var curb_material := StandardMaterial3D.new()
    curb_material.albedo_color = Color(0.48, 0.47, 0.42)
    curb_material.roughness = 0.92
    for side_sign in [-1.0, 1.0]:
        var curb_points: Array[Vector3] = []
        for index in range(samples.size()):
            var previous: Vector3 = samples[(index - 1 + samples.size()) % samples.size()]
            var next: Vector3 = samples[(index + 1) % samples.size()]
            var tangent := (next - previous).normalized()
            var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
            curb_points.append(samples[index] + side * (side_sign * 4.55) + Vector3.UP * 0.10)
        var curb := MeshInstance3D.new()
        curb.mesh = _create_ribbon(curb_points, 0.22, 0.025)
        curb.material_override = curb_material
        road_root.add_child(curb)

func _sample_route_polyline(points: Array, target_spacing: float) -> Array[Vector3]:
    # Keep the actual OSM street bends: do not spline-smooth the mapped route
    # into shortcuts that leave the real street centerlines.
    var samples: Array[Vector3] = []
    if points.size() < 2:
        return samples
    for index in range(points.size()):
        var a: Vector3 = points[index]
        var b: Vector3 = points[(index + 1) % points.size()]
        var length := a.distance_to(b)
        var steps := maxi(1, int(ceil(length / maxf(target_spacing, 1.0))))
        for step in range(steps):
            samples.append(a.lerp(b, float(step) / float(steps)))
    return samples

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

func _rail_collision_shape(a: Vector3, b: Vector3, side_sign: float) -> CollisionShape3D:
    var direction := (b - a).normalized()
    var length := a.distance_to(b)
    var side := Vector3(direction.z, 0.0, -direction.x).normalized()
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(0.42, 1.0, length + 0.30)
    collision.shape = shape
    collision.position = (a + b) * 0.5 + side * (7.15 * side_sign) + Vector3(0, 0.52, 0)
    collision.rotation.y = atan2(-direction.x, -direction.z)
    return collision

func _add_road_markings(samples: Array[Vector3]) -> void:
    # Dashed center line and continuous edge guides make the road read like a
    # purpose-built circuit instead of a plain colored ribbon.
    var line_material := StandardMaterial3D.new()
    line_material.albedo_color = Color(0.92, 0.91, 0.78)
    line_material.roughness = 0.82
    var edge_material := StandardMaterial3D.new()
    edge_material.albedo_color = Color(0.82, 0.86, 0.90)
    edge_material.roughness = 0.78
    var count := samples.size()
    for index in range(0, count, 8):
        var a: Vector3 = samples[index]
        var b: Vector3 = samples[(index + 3) % count]
        var tangent := (b - a).normalized()
        var dash := MeshInstance3D.new()
        var dash_mesh := BoxMesh.new()
        dash_mesh.size = Vector3(0.14, 0.035, a.distance_to(b) * 0.72)
        dash.mesh = dash_mesh
        dash.material_override = line_material
        dash.position = (a + b) * 0.5 + Vector3.UP * 0.075
        dash.rotation.y = atan2(-tangent.x, -tangent.z)
        road_root.add_child(dash)
    var road_edge_offset := 3.85 if track_index == 0 else 6.45
    for side_sign in [-1.0, 1.0]:
        var edge_points: Array[Vector3] = []
        for index in range(count):
            var previous: Vector3 = samples[(index - 1 + count) % count]
            var next: Vector3 = samples[(index + 1) % count]
            var tangent := (next - previous).normalized()
            var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
            edge_points.append(samples[index] + side * (side_sign * road_edge_offset) + Vector3.UP * 0.07)
        var edge_line := MeshInstance3D.new()
        edge_line.mesh = _create_ribbon(edge_points, 0.10, 0.012)
        edge_line.material_override = edge_material
        road_root.add_child(edge_line)


func _add_track_surface_details(samples: Array[Vector3]) -> void:
    # Raised red/white kerbs on both sides give drivers a clear apex and
    # track-limit reference. Geometry is static and deliberately low-poly.
    var kerb_red := StandardMaterial3D.new()
    kerb_red.albedo_color = Color(0.82, 0.075, 0.055)
    kerb_red.roughness = 0.86
    var kerb_white := StandardMaterial3D.new()
    kerb_white.albedo_color = Color(0.88, 0.88, 0.82)
    kerb_white.roughness = 0.86
    var count := samples.size()
    if track_index != 0:
        for side_sign in [-1.0, 1.0]:
            for index in range(0, count, 5):
                var a: Vector3 = samples[index]
                var b: Vector3 = samples[(index + 4) % count]
                var direction := b - a
                direction.y = 0.0
                if direction.length() < 0.1:
                    continue
                var side := Vector3(direction.normalized().z, 0.0, -direction.normalized().x)
                var kerb := MeshInstance3D.new()
                var block := BoxMesh.new()
                block.size = Vector3(0.58, 0.10, maxf(0.8, a.distance_to(b) * 0.68))
                kerb.mesh = block
                kerb.material_override = kerb_red if int(index / 5) % 2 == 0 else kerb_white
                kerb.position = (a + b) * 0.5 + side * (side_sign * 6.72) + Vector3.UP * 0.10
                kerb.rotation.y = atan2(-direction.x, -direction.z)
                road_root.add_child(kerb)
    # Short painted start/finish reference bars are placed across the track.
    # They are visual only and do not interfere with the collision deck.
    var start_a: Vector3 = samples[0]
    var start_b: Vector3 = samples[1]
    var start_direction := (start_b - start_a).normalized()
    var start_line := MeshInstance3D.new()
    var start_mesh := BoxMesh.new()
    start_mesh.size = Vector3(13.7, 0.035, 0.34)
    start_line.mesh = start_mesh
    var start_material := StandardMaterial3D.new()
    start_material.albedo_color = Color(0.92, 0.92, 0.86)
    start_material.roughness = 0.9
    start_line.material_override = start_material
    start_line.position = start_a + Vector3.UP * 0.09
    start_line.rotation.y = atan2(-start_direction.x, -start_direction.z)
    road_root.add_child(start_line)


func _offset_track_samples(samples: Array[Vector3], distance: float) -> Array[Vector3]:
    var result: Array[Vector3] = []
    for index in range(samples.size()):
        var previous: Vector3 = samples[(index - 1 + samples.size()) % samples.size()]
        var next: Vector3 = samples[(index + 1) % samples.size()]
        var tangent := (next - previous).normalized()
        var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
        result.append(samples[index] + side * distance)
    return result


func _add_track_terrain(samples: Array[Vector3]) -> void:
    # Large terrain ribbon follows circuit elevation instead of leaving a flat,
    # floating road over an empty plane. All scenery is static low-poly geometry.
    var terrain_color := Color(0.12, 0.22, 0.12)
    var gravel_color := Color(0.42, 0.40, 0.34)
    if track_index == 0:
        terrain_color = Color(0.055, 0.075, 0.10)
        gravel_color = Color(0.20, 0.22, 0.25)
    elif track_index == 1:
        terrain_color = Color(0.48, 0.30, 0.15)
        gravel_color = Color(0.66, 0.46, 0.25)
    elif track_index == 2:
        terrain_color = Color(0.10, 0.30, 0.24)
        gravel_color = Color(0.72, 0.64, 0.48)
    elif track_index == 3:
        terrain_color = Color(0.24, 0.30, 0.25)
        gravel_color = Color(0.48, 0.50, 0.48)
    elif track_index == 4:
        terrain_color = Color(0.10, 0.14, 0.10)
        gravel_color = Color(0.48, 0.46, 0.39)
    elif track_index == 5:
        terrain_color = Color(0.045, 0.06, 0.085)
        gravel_color = Color(0.18, 0.20, 0.23)
    elif track_index == 6:
        terrain_color = Color(0.12, 0.31, 0.25)
        gravel_color = Color(0.77, 0.68, 0.48)
    var terrain_material := StandardMaterial3D.new()
    terrain_material.albedo_color = terrain_color
    terrain_material.roughness = 1.0
    var terrain := MeshInstance3D.new()
    terrain.mesh = _create_ribbon(samples, 220.0, -0.30)
    terrain.material_override = terrain_material
    road_root.add_child(terrain)
    var gravel_material := StandardMaterial3D.new()
    gravel_material.albedo_color = gravel_color
    gravel_material.roughness = 1.0
    for side_sign in [-1.0, 1.0]:
        var outer_samples := _offset_track_samples(samples, side_sign * 19.0)
        var gravel := MeshInstance3D.new()
        gravel.mesh = _create_ribbon(outer_samples, 10.0, -0.16)
        gravel.material_override = gravel_material
        road_root.add_child(gravel)
    if track_index == 2:
        # Coastal water sits beyond the beach apron, clearly separated from road.
        var water := MeshInstance3D.new()
        var water_mesh := PlaneMesh.new()
        water_mesh.size = Vector2(170.0, 150.0)
        water.mesh = water_mesh
        var water_material := StandardMaterial3D.new()
        water_material.albedo_color = Color(0.025, 0.22, 0.34)
        water_material.metallic = 0.28
        water_material.roughness = 0.20
        water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        water_material.albedo_color.a = 0.92
        water.material_override = water_material
        water.position = Vector3(105.0, -0.42, 0.0)
        road_root.add_child(water)
    elif track_index == 3:
        # Layered rock faces frame the mountain route and make elevation readable.
        var rock_material := StandardMaterial3D.new()
        rock_material.albedo_color = Color(0.25, 0.29, 0.31)
        rock_material.roughness = 1.0
        for i in range(0, samples.size(), 24):
            var p: Vector3 = samples[i]
            var q: Vector3 = samples[(i + 1) % samples.size()]
            var tangent := (q - p).normalized()
            var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
            for sign_side in [-1.0, 1.0]:
                var cliff := MeshInstance3D.new()
                var rock := CylinderMesh.new()
                rock.top_radius = 2.0 + float(i % 3)
                rock.bottom_radius = 5.0 + float(i % 4)
                rock.height = 8.0 + float(i % 7)
                rock.radial_segments = 6
                cliff.mesh = rock
                cliff.material_override = rock_material
                cliff.position = p + side * sign_side * 31.0 + Vector3.UP * (rock.height * 0.5 - 0.4)
                cliff.rotation = Vector3(0.0, float(i) * 0.13, 0.12 * sign_side)
                road_root.add_child(cliff)



func _add_track_lights(points: Array) -> void:
    var stride := 4 if track_index == 0 else 1
    for index in range(0, points.size(), stride):
        var p: Vector3 = points[index]
        var pole := MeshInstance3D.new()
        var mesh := CylinderMesh.new()
        mesh.top_radius = 0.08
        mesh.bottom_radius = 0.12
        mesh.height = 5.0
        pole.mesh = mesh
        var material := StandardMaterial3D.new()
        material.albedo_color = Color(0.18,0.15,0.12) if track_index == 0 else Color(0.12,0.16,0.22)
        pole.material_override = material
        pole.position = p + Vector3(-10,2.5,0)
        road_root.add_child(pole)
        var light := OmniLight3D.new()
        light.position = p + Vector3(-10,4.5,0)
        light.light_color = Color(1.0,0.72,0.46) if track_index == 0 else Color(0.18,0.75,1.0)
        light.light_energy = 0.65 if track_index == 0 else 2.2
        light.omni_range = 10.0 if track_index == 0 else 18.0
        road_root.add_child(light)


func _add_track_edge_details(samples: Array[Vector3]) -> void:
    var edge_color := Color(0.08, 0.88, 1.0)
    if track_index == 1:
        edge_color = Color(1.0, 0.62, 0.16)
    elif track_index == 2:
        edge_color = Color(0.12, 0.82, 0.68)
    elif track_index == 3:
        edge_color = Color(0.78, 0.88, 0.96)
    elif track_index == 4:
        edge_color = Color(1.0, 0.28, 0.12)
    elif track_index == 5:
        edge_color = Color(0.62, 0.35, 1.0)
    var edge_material := StandardMaterial3D.new()
    edge_material.albedo_color = edge_color
    edge_material.emission_enabled = true
    edge_material.emission = edge_color * 0.24
    edge_material.roughness = 0.48
    for side_sign in [-1.0, 1.0]:
        var edge_samples: Array[Vector3] = []
        for index in range(samples.size()):
            var previous: Vector3 = samples[(index - 1 + samples.size()) % samples.size()]
            var next: Vector3 = samples[(index + 1) % samples.size()]
            var tangent := (next - previous).normalized()
            var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
            edge_samples.append(samples[index] + side * (side_sign * 6.62) + Vector3.UP * 0.075)
        var edge := MeshInstance3D.new()
        edge.mesh = _create_ribbon(edge_samples, 0.20, 0.018)
        edge.material_override = edge_material
        road_root.add_child(edge)
    # Alternating low-profile kerbs add racing-circuit detail without costly shaders.
    var kerb_red := StandardMaterial3D.new()
    kerb_red.albedo_color = Color(0.92, 0.12, 0.10)
    var kerb_light := StandardMaterial3D.new()
    kerb_light.albedo_color = Color(0.90, 0.93, 0.96)
    for index in range(0, samples.size(), 5):
        var point: Vector3 = samples[index]
        var next: Vector3 = samples[(index + 1) % samples.size()]
        var tangent := (next - point).normalized()
        var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
        for side_sign in [-1.0, 1.0]:
            var kerb := MeshInstance3D.new()
            var kerb_mesh := BoxMesh.new()
            kerb_mesh.size = Vector3(0.52, 0.10, 0.82)
            kerb.mesh = kerb_mesh
            kerb.material_override = kerb_red if (index / 5) % 2 == 0 else kerb_light
            kerb.position = point + side * (side_sign * 6.98) + Vector3.UP * 0.065
            kerb.rotation.y = atan2(-tangent.x, -tangent.z)
            road_root.add_child(kerb)


func _add_track_scenery(samples: Array[Vector3]) -> void:
    var city_mat := StandardMaterial3D.new()
    city_mat.albedo_color = Color(0.055, 0.075, 0.12)
    city_mat.metallic = 0.32
    city_mat.roughness = 0.56
    var nature_mat := StandardMaterial3D.new()
    nature_mat.albedo_color = Color(0.10, 0.28, 0.14)
    nature_mat.roughness = 0.88
    var trunk_mat := StandardMaterial3D.new()
    trunk_mat.albedo_color = Color(0.24, 0.14, 0.075)
    var neon_mat := StandardMaterial3D.new()
    neon_mat.albedo_color = Color(0.04, 0.72, 0.92)
    neon_mat.emission_enabled = true
    neon_mat.emission = Color(0.02, 0.38, 0.58)
    var window_mat := StandardMaterial3D.new()
    window_mat.albedo_color = Color(0.35, 0.78, 1.0)
    window_mat.emission_enabled = true
    window_mat.emission = Color(0.12, 0.42, 0.82)
    var desert_mat := StandardMaterial3D.new()
    desert_mat.albedo_color = Color(0.48, 0.29, 0.15)
    var snow_mat := StandardMaterial3D.new()
    snow_mat.albedo_color = Color(0.76, 0.84, 0.90)
    for i in range(0, samples.size(), 8):
        var p: Vector3 = samples[i]
        var q: Vector3 = samples[(i + 1) % samples.size()]
        var tangent := (q - p).normalized()
        var side := Vector3(tangent.z, 0.0, -tangent.x).normalized()
        for sign_side in [-1.0, 1.0]:
            var pos: Vector3 = p + side * (14.5 + float((i * 3) % 5)) * sign_side
            if track_index == 0 or track_index == 5:
                var height := 10.0 + float((i * 7) % 17)
                var building := MeshInstance3D.new()
                var building_mesh := BoxMesh.new()
                building_mesh.size = Vector3(4.4, height, 4.8)
                building.mesh = building_mesh
                building.material_override = city_mat
                building.position = pos + Vector3(0, height * 0.5, 0)
                road_root.add_child(building)
                for floor_index in range(1, int(height / 3.2)):
                    var window := MeshInstance3D.new()
                    var window_mesh := BoxMesh.new()
                    window_mesh.size = Vector3(4.48, 0.10, 0.12)
                    window.mesh = window_mesh
                    window.material_override = window_mat if (floor_index + i) % 3 != 0 else neon_mat
                    window.position = pos + Vector3(0, float(floor_index) * 3.0, 2.43)
                    road_root.add_child(window)
                var roof_band := MeshInstance3D.new()
                var band_mesh := BoxMesh.new()
                band_mesh.size = Vector3(4.55, 0.16, 4.95)
                roof_band.mesh = band_mesh
                roof_band.material_override = neon_mat
                roof_band.position = pos + Vector3(0, height * 0.76, 0)
                road_root.add_child(roof_band)
            elif track_index == 1:
                var mesa := MeshInstance3D.new()
                var mesa_mesh := CylinderMesh.new()
                mesa_mesh.top_radius = 1.8
                mesa_mesh.bottom_radius = 4.2
                mesa_mesh.height = 7.5 + float(i % 4)
                mesa_mesh.radial_segments = 7
                mesa.mesh = mesa_mesh
                mesa.material_override = desert_mat
                mesa.position = pos + Vector3(0, mesa_mesh.height * 0.5 - 0.4, 0)
                mesa.rotation.y = float(i) * 0.31
                road_root.add_child(mesa)
            else:
                var trunk := MeshInstance3D.new()
                var trunk_mesh := CylinderMesh.new()
                trunk_mesh.top_radius = 0.16
                trunk_mesh.bottom_radius = 0.24
                trunk_mesh.height = 2.2
                trunk_mesh.radial_segments = 6
                trunk.mesh = trunk_mesh
                trunk.material_override = trunk_mat
                trunk.position = pos + Vector3(0, 1.1, 0)
                road_root.add_child(trunk)
                var crown := MeshInstance3D.new()
                var crown_mesh := CylinderMesh.new()
                crown_mesh.top_radius = 0.0
                crown_mesh.bottom_radius = 1.55 if track_index != 3 else 1.9
                crown_mesh.height = 3.7 if track_index != 3 else 4.8
                crown_mesh.radial_segments = 7
                crown.mesh = crown_mesh
                crown.material_override = nature_mat
                crown.position = pos + Vector3(0, 3.9, 0)
                road_root.add_child(crown)
                if track_index == 3:
                    var snow_cap := MeshInstance3D.new()
                    var cap_mesh := CylinderMesh.new()
                    cap_mesh.top_radius = 0.0
                    cap_mesh.bottom_radius = 0.9
                    cap_mesh.height = 1.2
                    cap_mesh.radial_segments = 7
                    snow_cap.mesh = cap_mesh
                    snow_cap.material_override = snow_mat
                    snow_cap.position = pos + Vector3(0, 5.8, 0)
                    road_root.add_child(snow_cap)

func _cuban_material(color: Color, roughness_value: float = 0.86) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness_value
    return material


func _add_cuban_landmarks(samples: Array[Vector3]) -> void:
    # Purpose-built, low-poly Cuban landmarks. Static meshes keep Android costs low.
    var facade_colors := [
        Color(0.88,0.70,0.47), Color(0.72,0.28,0.18), Color(0.32,0.57,0.62),
        Color(0.88,0.82,0.65), Color(0.69,0.73,0.55), Color(0.79,0.43,0.23)
    ]
    var wall_mats: Array[StandardMaterial3D] = []
    for color in facade_colors:
        wall_mats.append(_cuban_material(color))
    var roof_mat := _cuban_material(Color(0.28,0.12,0.09))
    var trim_mat := _cuban_material(Color(0.93,0.84,0.66))
    var window_mat := _cuban_material(Color(0.08,0.19,0.24),0.28)
    var wood_mat := _cuban_material(Color(0.20,0.095,0.045))
    var palm_mat := _cuban_material(Color(0.24,0.13,0.065))
    var leaf_mat := _cuban_material(Color(0.10,0.34,0.16))
    var limestone_mat := _cuban_material(Color(0.29,0.40,0.25))
    var water_mat := _cuban_material(Color(0.025,0.30,0.43),0.24)

    if track_index == 1 or track_index == 4 or track_index == 5:
        # Colonial town blocks with varied pastel facades, tiled roofs,
        # shutters, balconies and corner arcades; placed on both sides of road.
        for i in range(0,samples.size(),16):
            var p: Vector3 = samples[i]
            var q: Vector3 = samples[(i+1)%samples.size()]
            var tangent := (q-p).normalized()
            var side := Vector3(tangent.z,0.0,-tangent.x).normalized()
            for sign_side in [-1.0,1.0]:
                var building_origin: Vector3 = p + side * sign_side * (19.0 + float((i*7)%5))
                var width := 5.8 + float(i%4)
                var depth := 4.8 + float((i+1)%4)
                var height := 7.5 + float((i*3)%6)
                var wall := MeshInstance3D.new()
                var box := BoxMesh.new()
                box.size = Vector3(width,height,depth)
                wall.mesh = box
                wall.material_override = wall_mats[(int(i/16) + int(sign_side+1.0)) % wall_mats.size()]
                wall.position = building_origin + Vector3(0,height*0.5,0)
                wall.rotation.y = atan2(-tangent.x,-tangent.z)
                road_root.add_child(wall)
                var roof := MeshInstance3D.new()
                var roof_mesh := BoxMesh.new()
                roof_mesh.size = Vector3(width+0.48,0.34,depth+0.48)
                roof.mesh = roof_mesh
                roof.material_override = roof_mat
                roof.position = building_origin + Vector3(0,height+0.12,0)
                roof.rotation.y = wall.rotation.y
                road_root.add_child(roof)
                # Front windows and wooden shutters.
                for floor_no in range(1,2 if height < 9.0 else 3):
                    for window_side in [-1.0,1.0]:
                        var win := MeshInstance3D.new()
                        var win_mesh := BoxMesh.new()
                        win_mesh.size = Vector3(0.72,1.15,0.10)
                        win.mesh = win_mesh
                        win.material_override = window_mat
                        var local := Vector3(window_side*width*0.27,1.5+float(floor_no-1)*2.7,depth*0.51)
                        win.position = building_origin + wall.rotation * local
                        win.rotation.y = wall.rotation.y
                        road_root.add_child(win)
                        var shutter := MeshInstance3D.new()
                        var shutter_mesh := BoxMesh.new()
                        shutter_mesh.size = Vector3(0.12,1.25,0.14)
                        shutter.mesh = shutter_mesh
                        shutter.material_override = wood_mat
                        shutter.position = win.position + wall.rotation * Vector3(0.48,0,0.02)
                        shutter.rotation.y = wall.rotation.y
                        road_root.add_child(shutter)
                # Continuous balcony slab and iron rails on selected blocks.
                if i % 32 == 0:
                    var balcony := MeshInstance3D.new()
                    var balcony_mesh := BoxMesh.new()
                    balcony_mesh.size = Vector3(width*0.78,0.13,0.75)
                    balcony.mesh = balcony_mesh
                    balcony.material_override = trim_mat
                    balcony.position = building_origin + wall.rotation * Vector3(0,3.1,depth*0.58)
                    balcony.rotation.y = wall.rotation.y
                    road_root.add_child(balcony)
                    for rail_x in range(-3,4):
                        var rail := MeshInstance3D.new()
                        var rail_mesh := CylinderMesh.new()
                        rail_mesh.top_radius = 0.025
                        rail_mesh.bottom_radius = 0.025
                        rail_mesh.height = 0.72
                        rail.mesh = rail_mesh
                        rail.material_override = wood_mat
                        rail.position = balcony.position + wall.rotation * Vector3(float(rail_x)*width*0.105,0.40,0)
                        road_root.add_child(rail)

    if track_index == 2 or track_index == 6:
        # Caribbean waterfront with a continuous blue sea, beach strip and palms.
        var sea := MeshInstance3D.new()
        var sea_mesh := PlaneMesh.new()
        sea_mesh.size = Vector2(240,190)
        sea.mesh = sea_mesh
        sea.material_override = water_mat
        sea.position = Vector3(112,-0.48,0)
        road_root.add_child(sea)
        var sand := MeshInstance3D.new()
        var sand_mesh := PlaneMesh.new()
        sand_mesh.size = Vector2(220,34)
        sand.mesh = sand_mesh
        sand.material_override = _cuban_material(Color(0.78,0.67,0.45))
        sand.position = Vector3(72,-0.40,0)
        road_root.add_child(sand)
        for i in range(0,samples.size(),20):
            var p: Vector3 = samples[i]
            var q: Vector3 = samples[(i+1)%samples.size()]
            var tangent := (q-p).normalized()
            var side := Vector3(tangent.z,0.0,-tangent.x).normalized()
            for sign_side in [-1.0,1.0]:
                var palm_position: Vector3 = p + side * sign_side * 25.0
                var trunk := MeshInstance3D.new()
                var trunk_mesh := CylinderMesh.new()
                trunk_mesh.top_radius = 0.12
                trunk_mesh.bottom_radius = 0.22
                trunk_mesh.height = 5.4
                trunk_mesh.radial_segments = 7
                trunk.mesh = trunk_mesh
                trunk.material_override = palm_mat
                trunk.position = palm_position + Vector3(0,2.7,0)
                trunk.rotation.z = -0.16 * sign_side
                road_root.add_child(trunk)
                for frond in range(6):
                    var leaf := MeshInstance3D.new()
                    var leaf_mesh := BoxMesh.new()
                    leaf_mesh.size = Vector3(0.18,0.10,3.0)
                    leaf.mesh = leaf_mesh
                    leaf.material_override = leaf_mat
                    leaf.position = palm_position + Vector3(0,5.25,0) + Vector3(sin(float(frond)*TAU/6.0)*1.15,0,cos(float(frond)*TAU/6.0)*1.15)
                    leaf.rotation.y = float(frond)*TAU/6.0
                    leaf.rotation.x = -0.22
                    road_root.add_child(leaf)

    if track_index == 3:
        # Viñales mogotes: broad rounded limestone karst hills, not snow mountains.
        for i in range(0,samples.size(),22):
            var p: Vector3 = samples[i]
            var q: Vector3 = samples[(i+1)%samples.size()]
            var tangent := (q-p).normalized()
            var side := Vector3(tangent.z,0.0,-tangent.x).normalized()
            for sign_side in [-1.0,1.0]:
                var hill := MeshInstance3D.new()
                var hill_mesh := CylinderMesh.new()
                hill_mesh.top_radius = 2.8 + float(i%4)
                hill_mesh.bottom_radius = 11.0 + float(i%5)
                hill_mesh.height = 18.0 + float(i%7)
                hill_mesh.radial_segments = 12
                hill.mesh = hill_mesh
                hill.material_override = limestone_mat
                hill.position = p + side*sign_side*37.0 + Vector3(0,hill_mesh.height*0.5-0.2,0)
                hill.rotation.y = float(i)*0.17
                road_root.add_child(hill)
                var green_cap := MeshInstance3D.new()
                var cap_mesh := SphereMesh.new()
                cap_mesh.radius = 6.5
                cap_mesh.height = 7.0
                green_cap.mesh = cap_mesh
                green_cap.material_override = leaf_mat
                green_cap.position = hill.position + Vector3(0,8.0,0)
                road_root.add_child(green_cap)

    if track_index == 5:
        # Santiago hillside silhouettes and warm harbour beacons at night.
        var beacon_mat := _cuban_material(Color(1.0,0.48,0.16),0.25)
        beacon_mat.emission_enabled = true
        beacon_mat.emission = Color(1.0,0.22,0.06)*0.8
        for p in samples:
            if int(p.x) % 3 == 0:
                var beacon := MeshInstance3D.new()
                var beacon_mesh := SphereMesh.new()
                beacon_mesh.radius = 0.28
                beacon.mesh = beacon_mesh
                beacon.material_override = beacon_mat
                beacon.position = p + Vector3(0,7.0,0)
                road_root.add_child(beacon)


func _spawn_vehicle() -> void:
    if vehicle_body:
        vehicle_body.queue_free()
    vehicle_body = RigidBody3D.new()
    vehicle_body.mass = 430.0
    vehicle_body.gravity_scale = 1.0
    vehicle_body.linear_damp = 0.12
    vehicle_body.angular_damp = 1.8
    vehicle_body.continuous_cd = true
    wheel_nodes.clear()
    wheel_data.clear()
    external_wheel_pivots.clear()
    drift_smoke_particles.clear()
    brake_lamp_materials.clear()
    add_child(vehicle_body)
    _place_vehicle_at_start()
    var chassis_shape := CollisionShape3D.new()
    var chassis_box := BoxShape3D.new()
    chassis_box.size = Vector3(1.48,0.62,2.75)
    chassis_shape.shape = chassis_box
    chassis_shape.position.y = 0.25
    vehicle_body.add_child(chassis_shape)
    var spec: Dictionary = VEHICLES[vehicle_index]
    var paint := StandardMaterial3D.new()
    paint.albedo_color = _vehicle_paint_color()
    paint.metallic = 0.72
    paint.roughness = 0.24
    paint.clearcoat_enabled = true
    paint.clearcoat = 0.65
    var external_model := _load_external_vehicle_model(vehicle_index)
    if external_model:
        vehicle_body.add_child(external_model)
        _collect_external_wheel_pivots(external_model)
        # Keep wheel raycast anchors for the existing suspension; the GLB contains its own tire meshes.
        if spec.kind == "CAR":
            for x in [-0.82,0.82]:
                for z in [-1.35,1.35]:
                    _add_wheel(vehicle_body,Vector3(x,-0.12,z),0.43)
        elif spec.kind == "TRIKE":
            _add_wheel(vehicle_body,Vector3(0,-0.25,1.08),0.39)
            _add_wheel(vehicle_body,Vector3(-0.62,-0.25,-0.76),0.40)
            _add_wheel(vehicle_body,Vector3(0.62,-0.25,-0.76),0.40)
        else:
            _add_wheel(vehicle_body,Vector3(0,-0.28,-0.78),0.48)
            _add_wheel(vehicle_body,Vector3(0,-0.28,0.82),0.48)
        for wheel in wheel_nodes:
            wheel.visible = false
    elif spec.kind == "CAR":
        # Fallback procedural vehicle remains available if a GLB is missing or fails to import.
        var design_id := vehicle_index
        var body_width: float = [1.92,1.84,2.02,1.88,1.96][design_id]
        var body_length: float = [4.35,4.55,4.18,4.42,4.28][design_id]
        _add_box_part(vehicle_body,Vector3(0,0.25,0),Vector3(body_width,0.55,body_length),paint)
        _add_original_car_details(vehicle_body, paint, design_id)
        _add_car_lighting_and_mirrors(vehicle_body, paint, design_id)
        _add_box_part(vehicle_body,Vector3(0,0.72,0.35),Vector3(1.45,0.55,1.8),_glass_material())
        _add_box_part(vehicle_body,Vector3(0,0.62,-1.6),Vector3(1.75,0.12,0.5),paint)
        _add_box_part(vehicle_body,Vector3(0,0.18,-2.0),Vector3(1.65,0.16,0.35),paint)
        _add_box_part(vehicle_body,Vector3(-0.72,0.42,-2.05),Vector3(0.12,0.72,0.12),paint)
        _add_box_part(vehicle_body,Vector3(0.72,0.42,-2.05),Vector3(0.12,0.72,0.12),paint)
        var lamps := StandardMaterial3D.new()
        lamps.albedo_color = Color(0.72,0.90,1.0)
        lamps.emission_enabled = true
        lamps.emission = Color(0.72,0.90,1.0)
        _add_box_part(vehicle_body,Vector3(-0.72,0.36,2.08),Vector3(0.42,0.12,0.08),lamps)
        _add_box_part(vehicle_body,Vector3(0.72,0.36,2.08),Vector3(0.42,0.12,0.08),lamps)
        for x in [-0.82,0.82]:
            for z in [-1.35,1.35]:
                _add_wheel(vehicle_body,Vector3(x,-0.12,z),0.43)
    elif spec.kind == "TRIKE":
        # Three-wheel Cuban taxi fallback remains playable if a GLB is absent.
        _add_box_part(vehicle_body,Vector3(0,0.18,-0.05),Vector3(1.28,0.45,2.05),paint)
        _add_box_part(vehicle_body,Vector3(0,0.60,-0.55),Vector3(1.02,0.70,0.82),_glass_material())
        _add_box_part(vehicle_body,Vector3(0,1.02,-0.50),Vector3(1.38,0.12,1.20),paint)
        _add_box_part(vehicle_body,Vector3(0,0.50,0.55),Vector3(1.12,0.18,0.72),paint)
        _add_wheel(vehicle_body,Vector3(0,-0.25,1.08),0.39)
        _add_wheel(vehicle_body,Vector3(-0.62,-0.25,-0.76),0.40)
        _add_wheel(vehicle_body,Vector3(0.62,-0.25,-0.76),0.40)
    else:
        # Fictional sportbike fallback; external CC0 superbike GLB is preferred.
        _add_box_part(vehicle_body,Vector3(0,0.35,0),Vector3(0.48,0.5,1.5),paint)
        _add_original_bike_details(vehicle_body, paint, vehicle_index - 5)
        _add_bike_hardware(vehicle_body, paint, vehicle_index - 5)
        _add_box_part(vehicle_body,Vector3(0,0.62,-0.2),Vector3(0.36,0.32,0.6),paint)
        _add_box_part(vehicle_body,Vector3(0,0.7,0.42),Vector3(0.38,0.08,0.7),_glass_material())
        _add_wheel(vehicle_body,Vector3(0,-0.28,-0.78),0.48)
        _add_wheel(vehicle_body,Vector3(0,-0.28,0.82),0.48)
    _create_drift_effects()
    # Camera is not parented to the RigidBody: avoids inherited physics jitter
    # and explicitly activates the viewport camera on Android.
    if follow_camera != null and is_instance_valid(follow_camera):
        follow_camera.queue_free()
    follow_camera = Camera3D.new()
    follow_camera.name = "RaceFollowCamera"
    follow_camera.fov = 78.0
    follow_camera.near = 0.1
    follow_camera.far = 600.0
    add_child(follow_camera)
    follow_camera.global_position = vehicle_body.global_position + Vector3(0, 4.2, 8.5)
    follow_camera.look_at(vehicle_body.global_position + Vector3(0, 0.7, 0), Vector3.UP)
    follow_camera.make_current()

func _create_drift_effects() -> void:
    if not is_instance_valid(vehicle_body) or VEHICLES[vehicle_index].kind != "CAR":
        return
    var smoke_material := StandardMaterial3D.new()
    smoke_material.albedo_color = Color(0.72, 0.75, 0.78, 0.42)
    smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    var smoke_mesh := SphereMesh.new()
    smoke_mesh.radius = 0.16
    smoke_mesh.height = 0.32
    smoke_mesh.material = smoke_material
    # Two low-count emitters sit behind the rear tires. CPU particles are
    # compatible with the Android Compatibility renderer and only emit in drift.
    for side in [-0.78, 0.78]:
        var smoke := CPUParticles3D.new()
        smoke.name = "RearTireDriftSmoke"
        smoke.position = Vector3(side, -0.12, -1.42)
        smoke.amount = 10
        smoke.lifetime = 0.55
        smoke.emitting = false
        smoke.explosiveness = 0.0
        smoke.direction = Vector3(0.0, 1.0, 0.0)
        smoke.spread = 38.0
        smoke.gravity = Vector3(0.0, 1.0, 0.0)
        smoke.initial_velocity_min = 0.35
        smoke.initial_velocity_max = 1.7
        smoke.angular_velocity_min = -35.0
        smoke.angular_velocity_max = 35.0
        smoke.scale_amount_min = 0.55
        smoke.scale_amount_max = 1.15
        smoke.mesh = smoke_mesh
        vehicle_body.add_child(smoke)
        drift_smoke_particles.append(smoke)

func _place_vehicle_at_start() -> void:
    if not is_instance_valid(vehicle_body):
        return
    var points: Array = _get_track_control_points()
    var direction: Vector3 = (points[1] - points[0]).normalized()
    vehicle_body.global_position = points[0] + Vector3.UP * 1.05
    vehicle_body.global_rotation = Vector3(0.0, atan2(-direction.x, -direction.z), 0.0)

func _reset_vehicle() -> void:
    _place_vehicle_at_start()
    vehicle_body.linear_velocity = Vector3.ZERO
    vehicle_body.angular_velocity = Vector3.ZERO
    speed_kmh = 0.0
    steering = 0.0
    if follow_camera != null and is_instance_valid(follow_camera):
        follow_camera.global_position = vehicle_body.global_position + vehicle_body.global_transform.basis * Vector3(0, 4.2, 8.5)
        follow_camera.look_at(vehicle_body.global_position + vehicle_body.global_transform.basis * Vector3(0, 0.7, -5), Vector3.UP)
        follow_camera.make_current()

func _collect_external_wheel_pivots(node: Node) -> void:
    if node is Node3D:
        var node_name := str(node.name).to_upper()
        if node_name.contains("SPIN PIVOT"):
            external_wheel_pivots.append(node as Node3D)
    for child in node.get_children():
        _collect_external_wheel_pivots(child)


func _load_external_vehicle_model(index: int) -> Node3D:
    var asset_path: String = [
        "res://assets/vehicles/bicitaxi_clasico.glb",
        "res://assets/vehicles/mototriciclo_cubano.glb",
        "res://assets/vehicles/triciclo_electrico_solar.glb",
        "res://assets/vehicles/ecotaxi_cubano.glb"
    ][index]
    if not ResourceLoader.exists(asset_path):
        return null
    var packed := load(asset_path) as PackedScene
    if packed == null:
        push_warning("External vehicle GLB could not be loaded: " + asset_path)
        return null
    var model := packed.instantiate() as Node3D
    if model == null:
        push_warning("External vehicle GLB root is not Node3D: " + asset_path)
        return null
    model.name = "ExternalGLB"
    # Mint source meshes are Y-up and approximately 1.88 m long. Scale cars and bikes separately.
    model.scale = Vector3.ONE
    # GLB source is authored facing Blender -Y; after glTF conversion it faces +Z.
    # Godot vehicle forward is -Z, so rotate the imported model 180 degrees.
    model.rotation.y = PI
    model.position.y = -0.63
    return model

func _add_original_car_details(parent: Node3D, paint: Material, design_id: int) -> void:
    var dark := StandardMaterial3D.new()
    dark.albedo_color = Color(0.025,0.035,0.045)
    dark.metallic = 0.35
    dark.roughness = 0.42
    var accent := StandardMaterial3D.new()
    accent.albedo_color = [Color(0.15,0.95,1.0),Color(1.0,0.82,0.12),Color(1.0,0.22,0.12),Color(0.9,0.35,0.08),Color(0.45,0.8,1.0)][design_id]
    accent.emission_enabled = true
    accent.emission = accent.albedo_color * 0.22
    # Sculpted visual cues: nose splitter, side skirts, rear diffuser, and model-specific wing.
    _add_box_part(parent,Vector3(0,0.02,2.18),Vector3(1.72,0.10,0.28),dark)
    _add_box_part(parent,Vector3(-0.91,0.02,0.15),Vector3(0.12,0.16,2.65),dark)
    _add_box_part(parent,Vector3(0.91,0.02,0.15),Vector3(0.12,0.16,2.65),dark)
    _add_box_part(parent,Vector3(0,0.03,-2.12),Vector3(1.42,0.12,0.30),dark)
    _add_box_part(parent,Vector3(-0.55,0.30,-2.12),Vector3(0.08,0.38,0.10),paint)
    _add_box_part(parent,Vector3(0.55,0.30,-2.12),Vector3(0.08,0.38,0.10),paint)
    # Different rear aero profiles, deliberately fictional.
    var wing_size: Vector3 = [Vector3(1.45,0.10,0.32),Vector3(1.68,0.12,0.38),Vector3(1.30,0.08,0.26),Vector3(1.58,0.10,0.30),Vector3(1.42,0.08,0.28)][design_id]
    _add_box_part(parent,Vector3(0,0.88,-1.82),wing_size,accent)
    _add_box_part(parent,Vector3(-0.58,0.64,-1.82),Vector3(0.08,0.38,0.10),dark)
    _add_box_part(parent,Vector3(0.58,0.64,-1.82),Vector3(0.08,0.38,0.10),dark)
    # Signature side vent / light strips vary by car.
    var vent_width: float = [0.32,0.24,0.40,0.28,0.36][design_id]
    _add_box_part(parent,Vector3(-0.78,0.42,0.72),Vector3(vent_width,0.08,0.42),accent)
    _add_box_part(parent,Vector3(0.78,0.42,0.72),Vector3(vent_width,0.08,0.42),accent)

func _add_original_bike_details(parent: Node3D, paint: Material, design_id: int) -> void:
    var dark := StandardMaterial3D.new()
    dark.albedo_color = Color(0.025,0.035,0.045)
    dark.roughness = 0.55
    var accent := StandardMaterial3D.new()
    accent.albedo_color = [Color(0.18,1.0,0.30),Color(1.0,0.12,0.12),Color(0.45,0.75,1.0),Color(1.0,0.18,0.12),Color(0.25,0.45,1.0)][design_id]
    accent.emission_enabled = true
    accent.emission = accent.albedo_color * 0.18
    # Distinct fictional tank contours, side winglets, tail and front fairing accents.
    var tank_size: Vector3 = [Vector3(0.52,0.30,0.56),Vector3(0.48,0.28,0.62),Vector3(0.54,0.26,0.58),Vector3(0.50,0.30,0.55),Vector3(0.56,0.28,0.64)][design_id]
    _add_box_part(parent,Vector3(0,0.72,-0.02),tank_size,paint)
    _add_box_part(parent,Vector3(-0.30,0.42,0.18),Vector3(0.18,0.10,0.42),accent)
    _add_box_part(parent,Vector3(0.30,0.42,0.18),Vector3(0.18,0.10,0.42),accent)
    _add_box_part(parent,Vector3(0,0.50,-0.62),Vector3(0.32,0.20,0.42),dark)
    _add_box_part(parent,Vector3(0,0.45,0.68),Vector3(0.36,0.12,0.24),accent)
    _add_box_part(parent,Vector3(-0.16,0.32,0.56),Vector3(0.08,0.18,0.28),dark)
    _add_box_part(parent,Vector3(0.16,0.32,0.56),Vector3(0.08,0.18,0.28),dark)

func _add_box_part(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    mesh_instance.material_override = material
    mesh_instance.position = pos
    parent.add_child(mesh_instance)

func _add_wheel(parent: Node3D, pos: Vector3, radius: float) -> void:
    var wheel := Node3D.new()
    wheel.position = pos
    parent.add_child(wheel)
    var tire := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = 0.25 if radius > 0.35 else 0.19
    mesh.radial_segments = 28
    tire.mesh = mesh
    var tire_mat := StandardMaterial3D.new()
    tire_mat.albedo_color = Color(0.018, 0.022, 0.028)
    tire_mat.roughness = 0.96
    tire.material_override = tire_mat
    tire.rotation_degrees.z = 90
    wheel.add_child(tire)
    var hub := MeshInstance3D.new()
    var hub_mesh := CylinderMesh.new()
    hub_mesh.top_radius = radius * 0.34
    hub_mesh.bottom_radius = radius * 0.34
    hub_mesh.height = 0.27 if radius > 0.35 else 0.21
    hub_mesh.radial_segments = 20
    hub.mesh = hub_mesh
    var hub_mat := StandardMaterial3D.new()
    hub_mat.albedo_color = Color(0.42, 0.52, 0.62)
    hub_mat.metallic = 0.86
    hub_mat.roughness = 0.22
    hub.material_override = hub_mat
    hub.rotation_degrees.z = 90
    wheel.add_child(hub)
    # Brake rotors and five-spoke alloy faces make the wheels read as real hardware.
    var rotor_mat := StandardMaterial3D.new()
    rotor_mat.albedo_color = Color(0.30, 0.35, 0.40)
    rotor_mat.metallic = 0.92
    rotor_mat.roughness = 0.30
    var spoke_mat := StandardMaterial3D.new()
    spoke_mat.albedo_color = Color(0.72, 0.78, 0.84)
    spoke_mat.metallic = 0.94
    spoke_mat.roughness = 0.20
    for face_sign in [-1.0, 1.0]:
        var rotor := MeshInstance3D.new()
        var rotor_mesh := CylinderMesh.new()
        rotor_mesh.top_radius = radius * 0.62
        rotor_mesh.bottom_radius = radius * 0.62
        rotor_mesh.height = 0.025
        rotor_mesh.radial_segments = 24
        rotor.mesh = rotor_mesh
        rotor.material_override = rotor_mat
        rotor.rotation_degrees.z = 90
        rotor.position.x = face_sign * 0.105
        wheel.add_child(rotor)
        for spoke_index in range(5):
            var spoke := MeshInstance3D.new()
            var spoke_mesh := BoxMesh.new()
            spoke_mesh.size = Vector3(0.035, radius * 0.68, 0.055)
            spoke.mesh = spoke_mesh
            spoke.material_override = spoke_mat
            spoke.position.x = face_sign * 0.145
            spoke.rotation.x = float(spoke_index) * TAU / 5.0
            wheel.add_child(spoke)
    # A compact visible damper links the wheel assembly to the chassis.
    # It moves with the suspension node and is cheap enough for mobile rendering.
    var damper_material := StandardMaterial3D.new()
    damper_material.albedo_color = Color(0.42, 0.48, 0.55)
    damper_material.metallic = 0.78
    damper_material.roughness = 0.28
    var damper := MeshInstance3D.new()
    var damper_mesh := CylinderMesh.new()
    damper_mesh.top_radius = 0.035
    damper_mesh.bottom_radius = 0.045
    damper_mesh.height = 0.34
    damper_mesh.radial_segments = 8
    damper.mesh = damper_mesh
    damper.material_override = damper_material
    damper.position = Vector3(0.0, radius * 0.72, 0.0)
    wheel.add_child(damper)
    wheel_nodes.append(wheel)
    wheel_data.append({"visual": wheel, "anchor": pos, "radius": radius})

func _nearest_track_point(position: Vector3) -> Vector3:
    if track_samples.is_empty():
        return position
    var nearest_point: Vector3 = track_samples[0]
    var nearest_distance := INF
    for point in track_samples:
        var flat_point := Vector3(point.x, position.y, point.z)
        var candidate := position.distance_to(flat_point)
        if candidate < nearest_distance:
            nearest_distance = candidate
            nearest_point = point
    return Vector3(nearest_point.x, position.y, nearest_point.z)

func _distance_to_track(position: Vector3) -> float:
    var nearest := _nearest_track_point(position)
    return Vector2(position.x - nearest.x, position.z - nearest.z).length()

func _calculate_target_yaw_rate(steer_input: float, forward_speed: float, handling: float) -> float:
    if absf(forward_speed) < 0.5 or absf(steer_input) < 0.01:
        return 0.0
    # A capped speed-sensitive yaw response avoids both sluggish cornering and
    # unrealistic spins at the 27 m/s mobile speed limit.
    var speed_response := minf(absf(forward_speed) * 0.055, 0.95)
    return clampf(-signf(forward_speed) * steer_input * speed_response * handling, -1.05, 1.05)


func _glass_material() -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.025,0.08,0.13,0.82)
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.metallic = 0.45
    material.roughness = 0.1
    return material

func _update_camera(delta: float) -> void:
    if follow_camera == null or not is_instance_valid(follow_camera):
        return
    if not follow_camera.current:
        follow_camera.make_current()
    # Low, close third-person chase framing: the tricycle remains prominent
    # while enough road stays visible ahead for corner reading on phone screens.
    var speed_factor := clampf(speed_kmh / 145.0, 0.0, 1.0)
    var target_z := 7.4 + speed_factor * 1.8
    var target_y := 3.05 + speed_factor * 0.55
    var local_offset := Vector3(0.0, target_y, target_z)
    var desired_position := vehicle_body.global_position + vehicle_body.global_transform.basis * local_offset
    follow_camera.global_position = follow_camera.global_position.lerp(desired_position, minf(delta * 4.6, 1.0))
    # A small speed-linked FOV shift adds momentum without fisheye distortion.
    var target_fov := 72.0 + speed_factor * 9.0
    follow_camera.fov = lerpf(follow_camera.fov, target_fov, minf(delta * 2.8, 1.0))
    var look_ahead := 7.0 + speed_factor * 6.0
    var look_target := vehicle_body.global_position + (-vehicle_body.global_transform.basis.z) * look_ahead + Vector3(0, 0.75, 0)
    follow_camera.look_at(look_target, Vector3.UP)
    # Subtle banking follows steering and drift but stays capped for mobile comfort.
    var camera_roll := -steering * clampf(speed_kmh / 220.0, 0.0, 1.0) * 0.045
    follow_camera.rotation.z = lerpf(follow_camera.rotation.z, camera_roll, minf(delta * 3.2, 1.0))

func _add_car_lighting_and_mirrors(parent: Node3D, paint: Material, design_id: int) -> void:
    var headlamp := StandardMaterial3D.new()
    headlamp.albedo_color = Color(0.78, 0.93, 1.0)
    headlamp.emission_enabled = true
    headlamp.emission = Color(0.65, 0.88, 1.0) * 0.65
    var tail := StandardMaterial3D.new()
    tail.albedo_color = Color(1.0, 0.035, 0.025)
    tail.emission_enabled = true
    tail.emission = Color(1.0, 0.02, 0.01) * 0.5
    brake_lamp_materials.append(tail)
    var dark := StandardMaterial3D.new()
    dark.albedo_color = Color(0.018, 0.025, 0.035)
    dark.metallic = 0.55
    dark.roughness = 0.32
    _add_box_part(parent, Vector3(-0.66, 0.42, 2.12), Vector3(0.48, 0.15, 0.10), headlamp)
    _add_box_part(parent, Vector3(0.66, 0.42, 2.12), Vector3(0.48, 0.15, 0.10), headlamp)
    _add_box_part(parent, Vector3(-0.66, 0.34, -2.13), Vector3(0.48, 0.12, 0.08), tail)
    _add_box_part(parent, Vector3(0.66, 0.34, -2.13), Vector3(0.48, 0.12, 0.08), tail)
    for side in [-1.0, 1.0]:
        _add_box_part(parent, Vector3(side * 0.92, 0.73, 0.55), Vector3(0.12, 0.08, 0.34), dark)
        _add_box_part(parent, Vector3(side * 1.02, 0.82, 0.48), Vector3(0.22, 0.12, 0.18), paint)
        _add_box_part(parent, Vector3(side * 0.91, 0.32, -1.45), Vector3(0.10, 0.08, 0.48), dark)
    _add_cylinder_part(parent, Vector3(-0.48, 0.12, -2.20), 0.10, 0.20, dark, Vector3(PI / 2.0, 0, 0))
    _add_cylinder_part(parent, Vector3(0.48, 0.12, -2.20), 0.10, 0.20, dark, Vector3(PI / 2.0, 0, 0))

func _add_bike_hardware(parent: Node3D, paint: Material, design_id: int) -> void:
    var metal := StandardMaterial3D.new()
    metal.albedo_color = Color(0.48, 0.55, 0.62)
    metal.metallic = 0.82
    metal.roughness = 0.22
    var rubber := StandardMaterial3D.new()
    rubber.albedo_color = Color(0.018, 0.022, 0.028)
    rubber.roughness = 0.78
    var lamp := StandardMaterial3D.new()
    lamp.albedo_color = Color(0.78, 0.94, 1.0)
    lamp.emission_enabled = true
    lamp.emission = Color(0.55, 0.82, 1.0) * 0.55
    for side in [-1.0, 1.0]:
        _add_cylinder_part(parent, Vector3(side * 0.13, 0.30, 0.77), 0.045, 0.72, metal, Vector3(0.18, 0, 0))
        _add_cylinder_part(parent, Vector3(side * 0.24, 0.94, 0.42), 0.035, 0.42, rubber, Vector3(0, 0, PI / 2.0))
        _add_box_part(parent, Vector3(side * 0.38, 0.98, 0.40), Vector3(0.16, 0.07, 0.12), metal)
        _add_cylinder_part(parent, Vector3(side * 0.11, 0.10, 0.83), 0.22, 0.035, metal, Vector3(PI / 2.0, 0, 0))
    _add_box_part(parent, Vector3(0, 0.91, 0.91), Vector3(0.32, 0.18, 0.10), lamp)
    _add_cylinder_part(parent, Vector3(0.25, 0.36, -0.38), 0.075, 0.86, metal, Vector3(0, 0, PI / 2.0))
    _add_box_part(parent, Vector3(0, 0.22, -0.78), Vector3(0.34, 0.08, 0.22), rubber)

func _add_cylinder_part(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, rotation: Vector3 = Vector3.ZERO) -> void:
    var part := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 12
    part.mesh = mesh
    part.material_override = material
    part.position = pos
    part.rotation = rotation
    parent.add_child(part)

func _create_hud() -> void:
    var layer := CanvasLayer.new()
    hud_layer = layer
    layer.layer = 5
    add_child(layer)
    var top_panel := PanelContainer.new()
    top_panel.position = Vector2(14, 12)
    top_panel.z_index = 40
    top_panel.custom_minimum_size = Vector2(210, 0)
    layer.add_child(top_panel)
    var top := VBoxContainer.new()
    top.add_theme_constant_override("separation", 1)
    top_panel.add_child(top)
    var brand_logo := TextureRect.new()
    brand_logo.name = "TRIKE_Official_Logo"
    brand_logo.texture = load("res://assets/branding/trike-logo.png") as Texture2D
    brand_logo.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
    brand_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    brand_logo.custom_minimum_size = Vector2(176, 76)
    brand_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top.add_child(brand_logo)
    hud_vehicle = _hud_label("ISLA EN 3 RUEDAS · by YEMG")
    top.add_child(hud_vehicle)
    hud_track = _hud_label("TRACK")
    top.add_child(hud_track)
    hud_speed = _hud_label("000 km/h")
    hud_speed.add_theme_font_size_override("font_size", 30)
    top.add_child(hud_speed)
    hud_nitro = _hud_label("NITRO 100%")
    top.add_child(hud_nitro)
    hud_telemetry = _hud_label("DIST 0.00 km | TIME 00:00")
    hud_telemetry.add_theme_font_size_override("font_size", 12)
    top.add_child(hud_telemetry)
    profile_label = _hud_label("CHAVITOS 0 · PINTURA 1/7")
    profile_label.add_theme_font_size_override("font_size", 12)
    top.add_child(profile_label)
    var paint_button := Button.new()
    paint_button.text = "PERSONALIZAR PINTURA"
    paint_button.mouse_filter = Control.MOUSE_FILTER_STOP
    paint_button.custom_minimum_size = Vector2(190, 34)
    paint_button.pressed.connect(_cycle_paint)
    top.add_child(paint_button)
    var daily_button := Button.new()
    daily_button.text = "DESAFÍO DIARIO"
    daily_button.mouse_filter = Control.MOUSE_FILTER_STOP
    daily_button.custom_minimum_size = Vector2(190, 38)
    daily_button.pressed.connect(_start_daily_challenge)
    top.add_child(daily_button)
    economy_button = Button.new()
    economy_button.name = "ChavitosCollectionButton"
    economy_button.text = "CHAVITOS · CARTAS"
    economy_button.custom_minimum_size = Vector2(190, 40)
    economy_button.pressed.connect(_toggle_economy_panel)
    top.add_child(economy_button)

    var select_row := HBoxContainer.new()
    # Top-right selectors expose the four Cuban tricycles and only the currently
    # available OSM route; additional circuits appear only after geographic validation.
    select_row.anchor_left = 1.0
    select_row.anchor_right = 1.0
    select_row.position = Vector2(-620, 14)
    select_row.custom_minimum_size = Vector2(500, 52)
    select_row.z_index = 45
    select_row.add_theme_constant_override("separation", 12)
    layer.add_child(select_row)
    var vehicle_picker := OptionButton.new()
    vehicle_picker.name = "VehiclePicker"
    vehicle_picker.custom_minimum_size = Vector2(188, 48)
    for vehicle in VEHICLES:
        vehicle_picker.add_item(str(vehicle.name))
    vehicle_picker.selected = vehicle_index
    vehicle_picker.item_selected.connect(_select_vehicle)
    select_row.add_child(vehicle_picker)
    var track_picker := OptionButton.new()
    track_picker.name = "TrackPicker"
    track_picker.custom_minimum_size = Vector2(190, 48)
    for track in TRACKS:
        track_picker.add_item(str(track.name))
    track_picker.selected = track_index
    track_picker.item_selected.connect(_select_track)
    select_row.add_child(track_picker)
    mode_button = Button.new()
    mode_button.text = "LIBRE"
    mode_button.custom_minimum_size = Vector2(92, 48)
    mode_button.mouse_filter = Control.MOUSE_FILTER_STOP
    mode_button.pressed.connect(_cycle_mode)
    select_row.add_child(mode_button)
    var reset_button := Button.new()
    reset_button.text = "RESET"
    reset_button.custom_minimum_size = Vector2(76, 48)
    reset_button.pressed.connect(_reset_vehicle)
    select_row.add_child(reset_button)
    # Nuevo sistema táctil nativo: TouchScreenButton + InputMap.
    # Godot administra cada dedo por separado; no hacemos hit-testing manual.
    graphics_button = Button.new()
    graphics_button.name = "GraphicsQualityButton"
    graphics_button.text = "GRÁFICOS · " + str(MOBILE_GRAPHICS.get_preset(graphics_preset).label)
    graphics_button.custom_minimum_size = Vector2(190, 34)
    graphics_button.pressed.connect(_cycle_graphics_quality)
    top.add_child(graphics_button)
    _create_native_drive_controls(layer)
    _create_cuba_map_overlay(layer)
    _create_lan_panel(layer)
    _create_economy_panel(layer)
    _layout_native_drive_controls()
    _layout_cuba_map_overlay()
    get_viewport().size_changed.connect(_layout_native_drive_controls)
    get_viewport().size_changed.connect(_layout_cuba_map_overlay)


var lan_qr: TextureRect
var lan_host_address := ""

func _create_cuba_map_overlay(layer: CanvasLayer) -> void:
    cuba_map_button = Button.new()
    cuba_map_button.name = "CubaMapButton"
    cuba_map_button.text = "MAPA DE CUBA"
    cuba_map_button.anchor_left = 1.0
    cuba_map_button.anchor_right = 1.0
    cuba_map_button.position = Vector2(-164.0, 72.0)
    cuba_map_button.custom_minimum_size = Vector2(148.0, 42.0)
    cuba_map_button.z_index = 55
    cuba_map_button.pressed.connect(func():
        cuba_map_panel.visible = not cuba_map_panel.visible
        cuba_map_button.text = "CERRAR MAPA" if cuba_map_panel.visible else "MAPA DE CUBA"
    )
    layer.add_child(cuba_map_button)

    cuba_map_panel = PanelContainer.new()
    cuba_map_panel.name = "CubaGeographicMapPanel"
    cuba_map_panel.visible = false
    cuba_map_panel.z_index = 100
    cuba_map_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    layer.add_child(cuba_map_panel)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 4)
    cuba_map_panel.add_child(column)
    var header := HBoxContainer.new()
    column.add_child(header)
    var title := _hud_label("CUBA REAL · GEOGRAFÍA OSM")
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var close := Button.new()
    close.text = "✕"
    close.custom_minimum_size = Vector2(42.0, 36.0)
    close.pressed.connect(func():
        cuba_map_panel.visible = false
        cuba_map_button.text = "MAPA DE CUBA"
    )
    header.add_child(close)

    cuba_map_view = CUBA_MAP_VIEW.new() as Control
    cuba_map_view.name = "CubaOverviewMap"
    cuba_map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    cuba_map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(cuba_map_view)

func _layout_cuba_map_overlay() -> void:
    if cuba_map_panel == null or cuba_map_view == null:
        return
    var viewport_size := get_viewport().get_visible_rect().size
    var panel_width := minf(620.0, viewport_size.x - 20.0)
    var panel_height := minf(390.0, viewport_size.y - 20.0)
    cuba_map_panel.anchor_left = 0.5
    cuba_map_panel.anchor_right = 0.5
    cuba_map_panel.anchor_top = 0.5
    cuba_map_panel.anchor_bottom = 0.5
    cuba_map_panel.offset_left = -panel_width * 0.5
    cuba_map_panel.offset_right = panel_width * 0.5
    cuba_map_panel.offset_top = -panel_height * 0.5
    cuba_map_panel.offset_bottom = panel_height * 0.5
    cuba_map_view.custom_minimum_size = Vector2(panel_width - 20.0, panel_height - 58.0)
    cuba_map_view.queue_redraw()

func _create_economy_panel(layer: CanvasLayer) -> void:
    economy_panel = PanelContainer.new()
    economy_panel.name = "TRIKEChavitosCollectionPanel"
    economy_panel.visible = false
    economy_panel.z_index = 130
    economy_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    layer.add_child(economy_panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    economy_panel.add_child(column)
    var header := HBoxContainer.new()
    column.add_child(header)
    var title := _hud_label("TRIKE · CHAVITOS Y COLECCIÓN")
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.add_theme_font_size_override("font_size", 17)
    header.add_child(title)
    var close := Button.new()
    close.text = "CERRAR"
    close.custom_minimum_size = Vector2(72, 38)
    close.pressed.connect(func(): economy_panel.visible = false)
    header.add_child(close)
    economy_summary = _hud_label("Cargando perfil local…")
    economy_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(economy_summary)
    var divider := HSeparator.new()
    column.add_child(divider)
    var collection_title := _hud_label("TARJETAS DE COLECCIÓN")
    collection_title.add_theme_font_size_override("font_size", 15)
    column.add_child(collection_title)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.custom_minimum_size = Vector2(0, 145)
    column.add_child(scroll)
    economy_collection = RichTextLabel.new()
    economy_collection.bbcode_enabled = true
    economy_collection.fit_content = true
    economy_collection.scroll_active = false
    economy_collection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    economy_collection.custom_minimum_size = Vector2(260, 100)
    scroll.add_child(economy_collection)
    var predict_title := _hud_label("TRIKE PREDICT · MODO LOCAL")
    predict_title.add_theme_font_size_override("font_size", 15)
    column.add_child(predict_title)
    var predict_note := _hud_label("El motor local admite mercados con participaciones bloqueadas, resolución única y devolución. Solo se resolverán con resultados locales verificables. No se mezcla con el saldo online.")
    predict_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    predict_note.add_theme_font_size_override("font_size", 12)
    column.add_child(predict_note)
    var online_note := _hud_label("ONLINE: billetera, mercado e intercambios permanecen desactivados hasta disponer de backend TRIKE autenticado y resultados de carrera verificados por servidor.")
    online_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    online_note.add_theme_font_size_override("font_size", 11)
    column.add_child(online_note)
    _layout_economy_panel()
    get_viewport().size_changed.connect(_layout_economy_panel)
    _refresh_economy_panel()

func _layout_economy_panel() -> void:
    if economy_panel == null:
        return
    var viewport_size := get_viewport().get_visible_rect().size
    var panel_width := minf(520.0, viewport_size.x - 24.0)
    var panel_height := minf(520.0, viewport_size.y - 24.0)
    economy_panel.anchor_left = 0.5
    economy_panel.anchor_right = 0.5
    economy_panel.anchor_top = 0.5
    economy_panel.anchor_bottom = 0.5
    economy_panel.offset_left = -panel_width * 0.5
    economy_panel.offset_right = panel_width * 0.5
    economy_panel.offset_top = -panel_height * 0.5
    economy_panel.offset_bottom = panel_height * 0.5

func _toggle_economy_panel() -> void:
    if economy_panel == null:
        return
    economy_panel.visible = not economy_panel.visible
    if economy_panel.visible:
        _refresh_economy_panel()

func _refresh_economy_panel() -> void:
    if offline_profile == null or economy_summary == null or economy_collection == null:
        return
    economy_summary.text = "SALDO OFFLINE: %d CHAVITOS\nPerfil local independiente · sin conexión necesaria · sin valor monetario" % offline_profile.balance
    var cards: Array[Dictionary] = offline_profile.get_collection()
    var card_lines := PackedStringArray()
    for card in cards:
        card_lines.append("[b]%s[/b]  ·  %s  ·  x%d\n%s" % [str(card.get("name","Carta")), str(card.get("rarity","COMÚN")), int(card.get("quantity",1)), str(card.get("description",""))])
    if card_lines.is_empty():
        economy_collection.text = "Todavía no tienes tarjetas."
    else:
        economy_collection.text = "\n\n".join(card_lines)
    if profile_label != null:
        profile_label.text = "CHAVITOS %d · PINTURA %d/7" % [offline_profile.balance, paint_index + 1]

func _create_lan_panel(layer: CanvasLayer) -> void:
    # Keep the multiplayer panel collapsed by default so it does not cover
    # the driving controls or race view on small Android displays.
    var toggle := Button.new()
    toggle.text = "LAN"
    toggle.anchor_left = 1.0
    toggle.anchor_right = 1.0
    toggle.position = Vector2(-108, 18)
    toggle.custom_minimum_size = Vector2(90, 48)
    layer.add_child(toggle)

    var panel := PanelContainer.new()
    panel.anchor_left = 1.0
    panel.anchor_right = 1.0
    panel.position = Vector2(-312, 72)
    panel.custom_minimum_size = Vector2(290, 340)
    panel.visible = false
    layer.add_child(panel)
    toggle.pressed.connect(func():
        panel.visible = not panel.visible
        toggle.text = "LAN ▲" if panel.visible else "LAN"
    )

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
    var qr_hint := _hud_label("HASTA 10 JUGADORES · Wi-Fi Direct / LAN · QR integrado")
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
    join_btn.text = "CONECTAR A SALA"
    join_btn.custom_minimum_size = Vector2(0, 48)
    join_btn.pressed.connect(_join_lan)
    column.add_child(join_btn)
    var scan_btn := Button.new()
    scan_btn.text = "ESCANEAR QR CON CÁMARA"
    scan_btn.custom_minimum_size = Vector2(0, 46)
    scan_btn.pressed.connect(_scan_lan_qr)
    column.add_child(scan_btn)
    var paste_btn := Button.new()
    paste_btn.text = "PEGAR CÓDIGO QR (ALTERNATIVA)"
    paste_btn.custom_minimum_size = Vector2(0, 42)
    paste_btn.pressed.connect(_paste_lan_qr)
    column.add_child(paste_btn)
    lan_status_label = _hud_label("Estado: sin conexión")
    lan_status_label.add_theme_font_size_override("font_size", 12)
    column.add_child(lan_status_label)

func _paste_lan_qr() -> void:
    # Android camera apps can copy the decoded QR text to clipboard. This
    # gives a reliable fallback on devices without an in-game scanner plugin.
    var clipboard_text := DisplayServer.clipboard_get().strip_edges()
    if clipboard_text.begins_with("YEMGRACE|"):
        lan_address_input.text = clipboard_text
        _join_lan()
    else:
        lan_status_label.text = "Escanea el QR con la cámara y copia el código para conectar."

func _get_wifi_ipv4() -> String:
    for address in IP.get_local_addresses():
        var value := str(address)
        if value.begins_with("192.168.") or value.begins_with("10.") or value.begins_with("172."):
            if not value.ends_with(".1") and value != "127.0.0.1":
                return value
    return ""

func _setup_mobile_bridge() -> void:
    if OS.get_name() != "Android" or not Engine.has_singleton("YemgMobileBridge"):
        return
    wifi_direct_bridge = Engine.get_singleton("YemgMobileBridge")
    wifi_direct_bridge.wifi_direct_ready.connect(_on_wifi_direct_ready)
    wifi_direct_bridge.qr_scanned.connect(_on_mobile_qr_scanned)
    wifi_direct_bridge.bridge_error.connect(_on_mobile_bridge_error)

func _scan_lan_qr() -> void:
    lan_requested_role = "client"
    if wifi_direct_bridge != null:
        wifi_direct_bridge.scanQr()
        lan_status_label.text = "Abriendo cámara para leer el QR de la sala…"
    else:
        _paste_lan_qr()

func _on_mobile_qr_scanned(payload: String) -> void:
    var parts := payload.split("|")
    if parts.size() == 5 and parts[0] == "YEMGRACE" and parts[1] == "2" and parts[2] == "LAN":
        lan_address_input.text = payload
        _join_lan()
    elif parts.size() == 5 and parts[0] == "YEMGRACE" and parts[1] == "WFD2":
        lan_status_label.text = "QR Wi-Fi Direct reconocido · enlazando con credenciales del grupo…"

func _on_wifi_direct_ready(role: String, host_ip: String, qr_payload: String) -> void:
    if role == "HOST":
        _host_lan_at_ip(host_ip, qr_payload)
    elif role == "CLIENT":
        lan_status_label.text = "Wi-Fi Direct conectado · anfitrión %s · iniciando ENet…" % host_ip
        _join_lan_address(host_ip, LAN_PORT)

func _on_mobile_bridge_error(message: String) -> void:
    if lan_status_label:
        lan_status_label.text = message
    # Only a user-requested host may fall back to same-Wi-Fi LAN. Never turn
    # a failed client join into an accidental second host.
    if lan_requested_role == "host" and (message.contains("Wi-Fi Direct") or message.contains("Permiso Wi-Fi denegado") or message.contains("Android 10+")):
        var fallback_ip := _get_wifi_ipv4()
        if _is_valid_ipv4(fallback_ip):
            lan_status_label.text = "Wi-Fi Direct no disponible · creando sala en la Wi-Fi actual…"
            _host_lan_at_ip(fallback_ip, "")

func _host_lan() -> void:
    lan_requested_role = "host"
    _close_lan_peer()
    if wifi_direct_bridge != null:
        lan_status_label.text = "Creando grupo Wi-Fi Direct…"
        wifi_direct_bridge.startHost()
        return
    _host_lan_at_ip(_get_wifi_ipv4(), "")

func _host_lan_at_ip(host_ip: String, qr_payload: String) -> void:
    _close_lan_peer()
    lan_peer = ENetMultiplayerPeer.new()
    var result := lan_peer.create_server(LAN_PORT, LAN_MAX_PLAYERS - 1)
    if result != OK:
        lan_status_label.text = "No se pudo crear la sala: %s" % error_string(result)
        return
    multiplayer.multiplayer_peer = lan_peer
    lan_host_address = host_ip.strip_edges()
    if lan_host_address.is_empty() or not _is_valid_ipv4(lan_host_address):
        lan_status_label.text = "Grupo creado, pero Android no entregó la IP real del anfitrión."
        lan_qr.set("data", "YEMGRACE|IP_PENDING|%d" % LAN_PORT)
        return
    lan_address_input.text = lan_host_address
    var final_qr := qr_payload if not qr_payload.is_empty() else "YEMGRACE|2|LAN|%s|%d" % [lan_host_address, LAN_PORT]
    lan_qr.set("data", final_qr)
    lan_status_label.text = "Sala activa · 1/%d jugadores · host %s:%d · esperando 9 rivales" % [LAN_MAX_PLAYERS, lan_host_address, LAN_PORT]

func _join_lan() -> void:
    var address := lan_address_input.text.strip_edges()
    var port := LAN_PORT
    if address.begins_with("YEMGRACE|"):
        var parts := address.split("|")
        if parts.size() == 5 and parts[1] == "2" and parts[2] == "LAN":
            address = parts[3].strip_edges()
            port = int(parts[4])
        elif parts.size() == 3:
            address = parts[1].strip_edges()
            port = int(parts[2])
        else:
            lan_status_label.text = "QR no válido o protocolo no compatible"
            return
    if address.is_empty():
        lan_status_label.text = "Introduce la IP o pega el contenido leído por un escáner externo"
        return
    if not _is_valid_ipv4(address):
        lan_status_label.text = "Dirección IPv4 no válida"
        return
    if port < 1 or port > 65535:
        lan_status_label.text = "Puerto inválido en el QR"
        return
    _join_lan_address(address, port)

func _join_lan_address(address: String, port: int) -> void:
    if not _is_valid_ipv4(address) or port < 1 or port > 65535:
        lan_status_label.text = "IP o puerto de la sala no válido."
        return
    lan_requested_role = "client"
    _close_lan_peer()
    lan_peer = ENetMultiplayerPeer.new()
    var result := lan_peer.create_client(address, port)
    if result != OK:
        lan_status_label.text = "No se pudo iniciar conexión: %s" % error_string(result)
        return
    multiplayer.multiplayer_peer = lan_peer
    lan_status_label.text = "Conectando automáticamente a %s:%d…" % [address, port]
    lan_attempt_token += 1
    var attempt := lan_attempt_token
    var attempted_peer := lan_peer
    _watch_lan_connection_timeout(attempt, attempted_peer, address, port)

func _watch_lan_connection_timeout(attempt: int, attempted_peer: ENetMultiplayerPeer, address: String, port: int) -> void:
    await get_tree().create_timer(15.0).timeout
    if attempt != lan_attempt_token or lan_peer != attempted_peer or multiplayer.multiplayer_peer != attempted_peer:
        return
    if attempted_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
        _close_lan_peer()
        if lan_status_label:
            lan_status_label.text = "No se pudo conectar a %s:%d. Comprueba que el anfitrión siga en sala y vuelve a escanear el QR." % [address, port]

func _is_valid_ipv4(address: String) -> bool:
    var parts := address.split(".")
    if parts.size() != 4:
        return false
    for part in parts:
        if not part.is_valid_int() or int(part) < 0 or int(part) > 255:
            return false
    return true

func _close_lan_peer() -> void:
    lan_attempt_token += 1
    if lan_peer != null:
        lan_peer.close()
    multiplayer.multiplayer_peer = null
    for peer_id in remote_racers.keys():
        if is_instance_valid(remote_racers[peer_id]):
            remote_racers[peer_id].queue_free()
    remote_racers.clear()

func _lan_player_count() -> int:
    # El servidor cuenta como jugador; los clientes remotos son los peers ENet.
    if lan_peer == null or multiplayer.multiplayer_peer == null:
        return 0
    return lan_players_reported if not multiplayer.is_server() and lan_players_reported > 0 else multiplayer.get_peers().size() + 1

func _broadcast_lan_player_count() -> void:
    if multiplayer.is_server():
        lan_players_reported = _lan_player_count()
        _receive_lan_player_count.rpc(lan_players_reported)

@rpc("authority", "call_remote", "reliable")
func _receive_lan_player_count(count: int) -> void:
    lan_players_reported = clampi(count, 1, LAN_MAX_PLAYERS)
    if not multiplayer.is_server() and lan_status_label:
        lan_status_label.text = "Conectado · %d/%d jugadores" % [lan_players_reported, LAN_MAX_PLAYERS]

func _on_peer_connected(peer_id: int) -> void:
    if multiplayer.is_server():
        lan_status_label.text = "Jugadores: %d/%d · conectado ID %d" % [_lan_player_count(), LAN_MAX_PLAYERS, peer_id]
        _broadcast_lan_player_count()

func _on_peer_disconnected(peer_id: int) -> void:
    if remote_racers.has(peer_id):
        remote_racers[peer_id].queue_free()
        remote_racers.erase(peer_id)
    if lan_status_label:
        lan_status_label.text = "Jugadores: %d/%d · salió ID %d" % [_lan_player_count(), LAN_MAX_PLAYERS, peer_id]
    _broadcast_lan_player_count()

func _on_connected_to_server() -> void:
    if lan_status_label:
        lan_status_label.text = "Conectado · %d/%d jugadores" % [_lan_player_count(), LAN_MAX_PLAYERS]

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
    # Trust the transport sender ID, not a client-supplied peer_id.
    var sender_id := multiplayer.get_remote_sender_id()
    if sender_id <= 1:
        return
    var safe_model_index := clampi(model_index, 0, VEHICLES.size() - 1)
    _relay_racer_state(position, rotation, safe_model_index, clampf(velocity_kmh, 0.0, float(VEHICLES[safe_model_index].speed)), sender_id)
    _relay_racer_state.rpc(position, rotation, safe_model_index, clampf(velocity_kmh, 0.0, float(VEHICLES[safe_model_index].speed)), sender_id)

@rpc("authority", "call_remote", "unreliable")
func _relay_racer_state(position: Vector3, rotation: Vector3, model_index: int, velocity_kmh: float, peer_id: int) -> void:
    if peer_id == multiplayer.get_unique_id():
        return
    if model_index < 0 or model_index >= VEHICLES.size():
        return
    var racer: Node3D = remote_racers.get(peer_id)
    if racer == null:
        racer = _make_remote_racer(model_index)
        add_child(racer)
        remote_racers[peer_id] = racer
        racer.global_position = position
        racer.global_rotation = rotation
    racer.set_meta("target_position", position)
    racer.set_meta("target_rotation", rotation)
    racer.set_meta("speed_kmh", velocity_kmh)

func _make_remote_racer(model_index: int) -> Node3D:
    var racer := Node3D.new()
    racer.name = "RemoteRacer_%d" % model_index
    var external_model := _load_external_vehicle_model(clampi(model_index, 0, VEHICLES.size() - 1))
    if external_model != null:
        racer.add_child(external_model)
    else:
        # Visible fallback in case a GLB is unavailable in an export.
        var mesh_instance := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(1.35, 1.55, 2.5)
        mesh_instance.mesh = mesh
        var material := StandardMaterial3D.new()
        material.albedo_color = VEHICLES[model_index].color
        material.metallic = 0.55
        material.roughness = 0.3
        mesh_instance.material_override = material
        racer.add_child(mesh_instance)
    return racer

func _hud_label(value: String) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_color_override("font_color",Color(0.45,0.98,0.88))
    label.add_theme_font_size_override("font_size",18)
    return label

func _button(parent: HBoxContainer,label: String,callback: Callable) -> void:
    var button := Button.new()
    button.text = label
    button.custom_minimum_size = Vector2(68,46)
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.focus_mode = Control.FOCUS_ALL
    button.pressed.connect(callback)
    parent.add_child(button)

var native_drive_buttons: Dictionary = {}
var native_drive_labels: Dictionary = {}
var cuba_map_panel: PanelContainer
var cuba_map_button: Button
var cuba_map_view: Control

func _create_native_drive_controls(layer: CanvasLayer) -> void:
    # Independent direction pads on the left and realistic pedals on the right.
    var definitions := [
        {"action":"yemg_steer_left","label":"IZQ.","kind":"left","color":Color(0.10,0.24,0.38,0.96),"size":Vector2(76,88)},
        {"action":"yemg_steer_right","label":"DER.","kind":"right","color":Color(0.10,0.24,0.38,0.96),"size":Vector2(76,88)},
        {"action":"yemg_brake","label":"FRENO","kind":"brake","color":Color(0.66,0.10,0.08,0.97),"size":Vector2(78,116)},
        {"action":"yemg_throttle","label":"ACELERAR","kind":"throttle","color":Color(0.04,0.43,0.18,0.97),"size":Vector2(78,116)},
        {"action":"yemg_nitro","label":"NITRO","kind":"nitro","color":Color(0.42,0.17,0.68,0.97),"size":Vector2(70,70)}
    ]
    for item in definitions:
        var action_name: String = item.action
        if not InputMap.has_action(action_name):
            InputMap.add_action(action_name)
        var touch := TouchScreenButton.new()
        touch.name = "Drive_" + action_name
        touch.action = action_name
        var hit_shape := RectangleShape2D.new()
        hit_shape.size = Vector2(128,128)
        touch.shape = hit_shape
        touch.scale = item.size / Vector2(128,128)
        touch.passby_press = true
        touch.texture_normal = _drive_button_texture(str(item.kind), item.color, false)
        touch.texture_pressed = _drive_button_texture(str(item.kind), item.color.lightened(0.24), true)
        touch.z_index = 20
        touch.add_to_group("touch_drive_buttons")
        layer.add_child(touch)
        native_drive_buttons[action_name] = touch
        var caption := Label.new()
        caption.text = str(item.label)
        caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
        caption.add_theme_color_override("font_color", Color.WHITE)
        caption.add_theme_color_override("font_shadow_color", Color(0,0,0,0.95))
        caption.add_theme_constant_override("shadow_offset_x", 1)
        caption.add_theme_constant_override("shadow_offset_y", 2)
        caption.add_theme_font_size_override("font_size", 10)
        caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
        caption.z_index = 21
        layer.add_child(caption)
        native_drive_labels[action_name] = caption

func _drive_button_texture(kind: String, base_color: Color, pressed: bool) -> Texture2D:
    var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
    image.fill(Color(0,0,0,0))
    for y in range(128):
        for x in range(128):
            if x >= 5 and x < 123 and y >= 5 and y < 123:
                var edge := minf(minf(float(x-5), float(122-x)), minf(float(y-5), float(122-y)))
                var c := base_color.darkened(0.22) if edge < 5.0 else base_color
                if y < 34:
                    c = c.lightened(0.12)
                if pressed:
                    c = c.lightened(0.12)
                image.set_pixel(x, y, c)
    for x in range(7,121):
        image.set_pixel(x, 6, Color(0.82,0.91,0.98,0.95))
        image.set_pixel(x, 121, Color(0.025,0.04,0.06,0.95))
    for y in range(7,121):
        image.set_pixel(6, y, Color(0.82,0.91,0.98,0.95))
        image.set_pixel(121, y, Color(0.025,0.04,0.06,0.95))
    if kind == "left" or kind == "right":
        var direction := -1.0 if kind == "left" else 1.0
        var arrow := PackedVector2Array([Vector2(64+direction*34,64),Vector2(64-direction*9,35),Vector2(64-direction*9,51),Vector2(64-direction*34,51),Vector2(64-direction*34,77),Vector2(64-direction*9,77),Vector2(64-direction*9,93)])
        _paint_drive_polygon(image, arrow, Color(0.95,0.98,1.0,1.0))
    elif kind == "brake" or kind == "throttle":
        var pedal := PackedVector2Array([Vector2(37,28),Vector2(91,28),Vector2(101,94),Vector2(27,94)])
        _paint_drive_polygon(image, pedal, Color(0.13,0.16,0.18,1.0))
        for rib in range(5):
            var yy := 39 + rib * 11
            for xx in range(35,94):
                var left_edge := 37 + int(float(yy-28)*10.0/66.0)
                var right_edge := 91 - int(float(yy-28)*10.0/66.0)
                if xx >= left_edge and xx <= right_edge:
                    image.set_pixel(xx, yy, Color(0.72,0.79,0.82,0.95))
                    image.set_pixel(xx, yy+1, Color(0.04,0.06,0.07,1.0))
        var accent := Color(1.0,0.83,0.78,1.0) if kind == "brake" else Color(0.78,1.0,0.80,1.0)
        _paint_drive_polygon(image, PackedVector2Array([Vector2(51,12),Vector2(77,12),Vector2(64,25)]), accent)
    else:
        var bolt := PackedVector2Array([Vector2(72,18),Vector2(42,69),Vector2(61,69),Vector2(53,108),Vector2(88,54),Vector2(68,54)])
        _paint_drive_polygon(image, bolt, Color(0.96,0.91,1.0,1.0))
    return ImageTexture.create_from_image(image)

func _paint_drive_polygon(image: Image, polygon: PackedVector2Array, color: Color) -> void:
    for y in range(128):
        for x in range(128):
            if Geometry2D.is_point_in_polygon(Vector2(x+0.5,y+0.5), polygon):
                image.set_pixel(x, y, color)

func _layout_native_drive_controls() -> void:
    if native_drive_buttons.is_empty():
        return
    var viewport_size := get_viewport().get_visible_rect().size
    var compact := viewport_size.x < 700.0 or viewport_size.y < 430.0
    var bottom := viewport_size.y - (58.0 if compact else 72.0)
    var right_gap := 12.0 if compact else 18.0
    var positions := {
        "yemg_steer_left": Vector2(48.0, bottom),
        "yemg_steer_right": Vector2(132.0, bottom),
        "yemg_brake": Vector2(viewport_size.x - 145.0, bottom),
        "yemg_throttle": Vector2(viewport_size.x - 57.0, bottom),
        "yemg_nitro": Vector2(viewport_size.x - 57.0, bottom - 112.0 - right_gap)
    }
    for action_name in positions:
        var button: TouchScreenButton = native_drive_buttons[action_name]
        button.position = positions[action_name]
        var button_size: Vector2 = Vector2(128,128) * button.scale
        var caption: Label = native_drive_labels[action_name]
        caption.position = positions[action_name] - button_size * 0.5 + Vector2(0, 8)
        caption.size = button_size - Vector2(0, 8)
        caption.add_theme_font_size_override("font_size", 9 if compact else 11)

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
        _release_all_drive_controls()

func _release_all_drive_controls() -> void:
    for action_name in ["yemg_steer_left", "yemg_steer_right", "yemg_throttle", "yemg_brake", "yemg_nitro"]:
        Input.action_release(action_name)



func _cycle_mode() -> void:
    daily_challenge_active = false
    race_mode = (race_mode + 1) % MODE_NAMES.size()
    # All solo modes are truly local: shut down any LAN peer before entering.
    _close_lan_peer()
    if mode_button != null:
        mode_button.text = "MODO: " + ["LIBRE", "VS IA", "CRONO", "RETO"][race_mode]
    if lan_status_label != null:
        lan_status_label.text = "Modo local · sin conexión"
    _reset_mode_session()

func _reset_mode_session() -> void:
    race_time = 0.0
    lap_count = 0
    race_finished = false
    race_started = true
    race_start_time = Time.get_ticks_msec() / 1000.0
    lap_start_time = race_start_time
    previous_track_sample = _nearest_track_sample(vehicle_body.global_position) if is_instance_valid(vehicle_body) else -1
    if is_instance_valid(ai_racer):
        ai_racer.queue_free()
    ai_racer = null
    ai_progress = 0.0
    if race_mode == 1:
        ai_racer = _make_remote_racer((vehicle_index + 1) % VEHICLES.size())
        ai_racer.name = "OfflineAIRival"
        add_child(ai_racer)
        # Start the AI a short distance ahead so the rival is immediately visible.
        ai_progress = float(track_samples.size()) * 0.12
        _update_ai_racer(0.0)

func _nearest_track_sample(position: Vector3) -> int:
    if track_samples.is_empty():
        return -1
    var nearest_index := 0
    var nearest_distance := INF
    for index in range(track_samples.size()):
        var sample: Vector3 = track_samples[index]
        var flat_sample := Vector3(sample.x, position.y, sample.z)
        var candidate_distance := position.distance_to(flat_sample)
        if candidate_distance < nearest_distance:
            nearest_distance = candidate_distance
            nearest_index = index
    return nearest_index

func _update_time_trial_progress() -> void:
    if track_samples.is_empty() or not is_instance_valid(vehicle_body):
        return
    var current_sample := _nearest_track_sample(vehicle_body.global_position)
    if current_sample < 0:
        return
    var sample_count := track_samples.size()
    if previous_track_sample >= int(sample_count * 0.78) and current_sample <= int(sample_count * 0.22):
        lap_count += 1
        var now := Time.get_ticks_msec() / 1000.0
        var lap_elapsed := now - lap_start_time
        var total_elapsed := now - race_start_time
        _save_lap_record(lap_elapsed)
        lap_start_time = now
        if lap_count >= TIME_TRIAL_LAPS:
            race_finished = true
            _save_total_record(total_elapsed)
            if race_mode == 3 and daily_challenge_active:
                _claim_daily_reward()
            _release_all_drive_controls()
    previous_track_sample = current_sample

func _update_ai_racer(delta: float) -> void:
    if not is_instance_valid(ai_racer) or track_samples.is_empty():
        return
    # Local deterministic rival moves at a controlled pace (~45 m/s); no networking.
    ai_progress = fmod(ai_progress + delta * 9.0, float(track_samples.size()))
    var index_a := int(ai_progress) % track_samples.size()
    var index_b := (index_a + 1) % track_samples.size()
    var blend := fposmod(ai_progress, 1.0)
    var point_a: Vector3 = track_samples[index_a]
    var point_b: Vector3 = track_samples[index_b]
    ai_racer.global_position = point_a.lerp(point_b, blend) + Vector3.UP * 0.9
    var direction := (point_b - point_a).normalized()
    if direction.length() > 0.01:
        ai_racer.global_rotation.y = atan2(-direction.x, -direction.z)

func _current_record_key() -> String:
    return str(VEHICLES[vehicle_index].name) + "|" + str(TRACKS[track_index].name)

func _load_local_records() -> void:
    profile_config.load("user://yemg_racing_profile.cfg")
    credits = int(profile_config.get_value("profile", "credits", 0))
    paint_index = clampi(int(profile_config.get_value("profile", "paint_index", 0)), 0, PAINT_PALETTE.size() - 1)
    daily_claimed_key = str(profile_config.get_value("profile", "daily_claimed_key", ""))
    var file := FileAccess.open("user://yemg_racing_records.json", FileAccess.READ)
    if file == null:
        records = {}
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    records = parsed if parsed is Dictionary else {}

func _save_lap_record(lap_time: float) -> void:
    var key := _current_record_key()
    var entry: Dictionary = records.get(key, {})
    var previous_best := float(entry.get("best_lap", 0.0))
    entry["last_lap"] = lap_time
    entry["best_lap"] = lap_time if previous_best <= 0.0 else minf(previous_best, lap_time)
    entry["laps"] = int(entry.get("laps", 0)) + 1
    entry["vehicle"] = VEHICLES[vehicle_index].name
    entry["track"] = TRACKS[track_index].name
    records[key] = entry
    _persist_local_records()

func _save_total_record(total_time: float) -> void:
    var key := _current_record_key()
    var entry: Dictionary = records.get(key, {})
    var previous_best := float(entry.get("best_total", 0.0))
    entry["last_total"] = total_time
    entry["best_total"] = total_time if previous_best <= 0.0 else minf(previous_best, total_time)
    entry["completed_trials"] = int(entry.get("completed_trials", 0)) + 1
    records[key] = entry
    _persist_local_records()

func _persist_local_records() -> void:
    profile_config.set_value("profile", "credits", credits)
    profile_config.set_value("profile", "paint_index", paint_index)
    profile_config.set_value("profile", "daily_claimed_key", daily_claimed_key)
    profile_config.save("user://yemg_racing_profile.cfg")
    var file := FileAccess.open("user://yemg_racing_records.json", FileAccess.WRITE)
    if file != null:
        file.store_string(JSON.stringify(records, "\t"))
        file.close()

func _format_time(seconds: float) -> String:
    if seconds <= 0.0:
        return "--:--.---"
    var minutes := int(seconds / 60.0)
    var whole_seconds := int(fmod(seconds, 60.0))
    var millis := int(fmod(seconds * 1000.0, 1000.0))
    return "%02d:%02d.%03d" % [minutes, whole_seconds, millis]

func _daily_key() -> String:
    var date := Time.get_date_dict_from_system()
    return "%04d-%02d-%02d" % [int(date.year), int(date.month), int(date.day)]

func _vehicle_paint_color() -> Color:
    return PAINT_PALETTE[paint_index]

func _cycle_paint() -> void:
    paint_index = (paint_index + 1) % PAINT_PALETTE.size()
    _persist_local_records()
    _spawn_vehicle()
    _reset_mode_session()
    if profile_label != null:
        profile_label.text = "CHAVITOS %d · PINTURA %d/7" % [offline_profile.balance if offline_profile != null else 0, paint_index + 1]

func _start_daily_challenge() -> void:
    var date := Time.get_date_dict_from_system()
    var seed_value := int(date.year) * 10000 + int(date.month) * 100 + int(date.day)
    track_index = posmod(seed_value, TRACKS.size())
    vehicle_index = posmod(int(seed_value / 7), VEHICLES.size())
    race_mode = 3
    daily_challenge_active = true
    _close_lan_peer()
    _build_track()
    _spawn_vehicle()
    _reset_mode_session()
    if mode_button != null:
        mode_button.text = "RETO DIARIO"
    if lan_status_label != null:
        lan_status_label.text = "Reto del día: completa 3 vueltas. Recompensa: %d Chavitos." % DAILY_REWARD_CREDITS
    if daily_claimed_key == _daily_key() and lan_status_label != null:
        lan_status_label.text = "Reto completado hoy. Puedes repetirlo, pero la recompensa diaria ya fue reclamada."

func _claim_daily_reward() -> void:
    var today := _daily_key()
    if daily_claimed_key == today:
        return
    if offline_profile == null or not offline_profile.award_chavitos(DAILY_REWARD_CREDITS, "Reto diario completado", "daily:" + today):
        return
    daily_claimed_key = today
    _persist_local_records()
    if profile_label != null:
        profile_label.text = "CHAVITOS %d · PINTURA %d/7" % [offline_profile.balance if offline_profile != null else 0, paint_index + 1]
    if lan_status_label != null:
        lan_status_label.text = "¡Reto diario completado! +%d Chavitos locales." % DAILY_REWARD_CREDITS

func _select_vehicle(index: int) -> void:
    if index < 0 or index >= VEHICLES.size():
        return
    vehicle_index = index
    speed_kmh = 0.0
    _spawn_vehicle()
    _reset_mode_session()

func _select_track(index: int) -> void:
    if index < 0 or index >= TRACKS.size():
        return
    track_index = index
    speed_kmh = 0.0
    _build_track()
    _spawn_vehicle()
    _reset_mode_session()

func _previous_vehicle() -> void:
    vehicle_index = (vehicle_index - 1 + VEHICLES.size()) % VEHICLES.size()
    speed_kmh = 0.0
    _spawn_vehicle()
    _reset_mode_session()

func _next_vehicle() -> void:
    vehicle_index = (vehicle_index + 1) % VEHICLES.size()
    speed_kmh = 0.0
    _spawn_vehicle()
    _reset_mode_session()

func _next_track() -> void:
    track_index = (track_index + 1) % TRACKS.size()
    speed_kmh = 0.0
    _build_track()
    _spawn_vehicle()
    _reset_mode_session()
