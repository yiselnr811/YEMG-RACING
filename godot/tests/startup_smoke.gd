extends SceneTree

func _initialize() -> void:
    call_deferred("_run_smoke_test")

func _fail(message: String) -> void:
    push_error("YEMG_SMOKE_FAIL: " + message)
    quit(1)

func _run_smoke_test() -> void:
    var packed := load("res://scenes/race_world.tscn") as PackedScene
    if packed == null:
        _fail("No se pudo cargar la escena principal.")
        return
    var world := packed.instantiate()
    root.add_child(world)
    for _frame in range(120):
        await process_frame
    if not is_instance_valid(world.get("vehicle_body")):
        _fail("El vehículo principal no se creó.")
        return
    if not is_instance_valid(world.get("follow_camera")):
        _fail("La cámara de seguimiento no se creó.")
        return
    if world.get("track_samples").size() < 20:
        _fail("La pista no generó suficientes puntos.")
        return
    if world.get("road_root").get_child_count() < 50:
        _fail("La pista no generó los bordes, barreras y elementos visuales.")
        return
    if world.get("wheel_nodes").size() < 2:
        _fail("No se generaron las ruedas del vehículo.")
        return
    var touch_hitboxes := world.get_tree().get_nodes_in_group("yemg_touch_hitboxes")
    if touch_hitboxes.size() < 5:
        _fail("No se crearon las cinco zonas táctiles nativas para giro, freno, aceleración y nitro.")
        return
    for action_name in ["yemg_steer_left", "yemg_steer_right", "yemg_throttle", "yemg_brake", "yemg_nitro"]:
        if not InputMap.has_action(action_name):
            _fail("Falta la acción de control táctil: " + action_name)
            return
    world.call("_cycle_control_mode")
    if int(world.get("control_mode")) != 1:
        _fail("No se pudo activar el joystick virtual.")
        return
    world.call("_cycle_control_mode")
    if int(world.get("control_mode")) != 2:
        _fail("No se pudo activar la dirección por inclinación.")
        return
    world.call("_cycle_control_mode")
    if int(world.get("control_mode")) != 0:
        _fail("No se pudo regresar a los botones táctiles.")
        return
    world.call("_cycle_steering_sensitivity")
    if not is_equal_approx(float(world.get("steering_sensitivity")), 1.35):
        _fail("No se pudo cambiar la sensibilidad de dirección.")
        return
    var road_body: StaticBody3D = world.get("road_root").get_node_or_null("SolidRoadCollision")
    if road_body == null or road_body.get_child_count() < world.get("track_samples").size() - 2:
        _fail("La pista no generó una base física sólida y continua.")
        return

    # Regression test: two independent fingers must keep throttle and steering active.
    world.set("active_drive_touches", {1: "throttle", 2: "steer_right"})
    world.call("_sync_drive_touches")
    if not bool(world.get("throttle")) or not bool(world.get("steer_right")):
        _fail("Acelerar y girar simultáneamente no mantiene ambos controles.")
        return
    world.set("active_drive_touches", {1: "throttle", 2: "steer_left"})
    world.call("_sync_drive_touches")
    if not bool(world.get("throttle")) or not bool(world.get("steer_left")):
        _fail("Acelerar y girar a la izquierda simultáneamente no funciona.")
        return
    world.set("active_drive_touches", {})
    world.call("_sync_drive_touches")

    # Verify each bundled car GLB imports and is attached to its roster slot.
    var car_assets := [
        "res://assets/vehicles/car_vortex.glb",
        "res://assets/vehicles/car_apex.glb",
        "res://assets/vehicles/car_falcon.glb",
        "res://assets/vehicles/car_phantom.glb",
        "res://assets/vehicles/car_voltis.glb"
    ]
    for vehicle_index in range(car_assets.size()):
        if not ResourceLoader.exists(car_assets[vehicle_index]) or ResourceLoader.load(car_assets[vehicle_index]) == null:
            _fail("No se pudo importar el modelo GLB: " + car_assets[vehicle_index])
            return
        world.set("vehicle_index", vehicle_index)
        world.call("_spawn_vehicle")
        await process_frame
        if world.get("vehicle_body").get_node_or_null("ExternalGLB") == null:
            _fail("El modelo GLB no se integró al vehículo " + str(vehicle_index))
            return

    # Verify the five CC0 motorcycle GLBs are imported and selectable.
    var bike_assets := [
        "res://assets/vehicles/bike_nitro.glb",
        "res://assets/vehicles/bike_rosso.glb",
        "res://assets/vehicles/bike_striker.glb",
        "res://assets/vehicles/bike_blaze.glb",
        "res://assets/vehicles/bike_hayate.glb"
    ]
    for bike_index in range(bike_assets.size()):
        if not ResourceLoader.exists(bike_assets[bike_index]) or ResourceLoader.load(bike_assets[bike_index]) == null:
            _fail("No se pudo importar el modelo de moto GLB: " + bike_assets[bike_index])
            return
        world.set("vehicle_index", bike_index + 5)
        world.call("_spawn_vehicle")
        await process_frame
        if world.get("vehicle_body").get_node_or_null("ExternalGLB") == null:
            _fail("El modelo GLB no se integró a la moto " + str(bike_index))
            return

    # Exercise all ten vehicle selections and all six track rebuilds.
    for _vehicle in range(10):
        world.call("_next_vehicle")
        await process_frame
    for _track in range(6):
        world.call("_next_track")
        await process_frame

    # Exercise free drive, offline AI and time-trial mode transitions.
    world.call("_cycle_mode")
    for _frame in range(30):
        await process_frame
    if not is_instance_valid(world.get("ai_racer")):
        _fail("No se creó el rival IA offline.")
        return
    world.call("_cycle_mode")
    for _frame in range(30):
        await process_frame
    if int(world.get("race_mode")) != 2:
        _fail("No se pudo activar el modo contrarreloj.")
        return

    # Simulate three legitimate start-line crossings and verify completion.
    var samples: Array = world.get("track_samples")
    var sample_count: int = samples.size()
    for lap in range(3):
        world.set("previous_track_sample", int(sample_count * 0.80))
        world.get("vehicle_body").global_position = samples[int(sample_count * 0.20)] + Vector3.UP
        world.call("_update_time_trial_progress")
        if int(world.get("lap_count")) != lap + 1:
            _fail("El contador de vueltas no avanzó correctamente.")
            return
        await process_frame
    if not bool(world.get("race_finished")):
        _fail("La contrarreloj no finalizó después de tres vueltas.")
        return

    # Verify that local record serialization can be written and read back.
    world.call("_save_lap_record", 61.25)
    var record_key: String = world.call("_current_record_key")
    if not world.get("records").has(record_key):
        _fail("No se guardó el récord local.")
        return

    # LAN capacity contract: host + nine remote peers = ten total players.
    var race_script := FileAccess.get_file_as_string("res://scripts/race_world.gd")
    if not race_script.contains("const LAN_MAX_PLAYERS := 10") or not race_script.contains("create_server(LAN_PORT, LAN_MAX_PLAYERS - 1)"):
        _fail("La sala LAN no está configurada para diez jugadores.")
        return

    print("YEMG_SMOKE_OK: escena, cámara, vehículo, seis pistas, diez vehículos, IA offline y récord local.")
    quit(0)
