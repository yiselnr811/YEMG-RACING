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
    world.call("_cycle_mode")
    for _frame in range(30):
        await process_frame

    # Verify that local record serialization can be written and read back.
    world.call("_save_lap_record", 61.25)
    var record_key: String = world.call("_current_record_key")
    if not world.get("records").has(record_key):
        _fail("No se guardó el récord local.")
        return

    print("YEMG_SMOKE_OK: escena, cámara, vehículo, seis pistas, diez vehículos, IA offline y récord local.")
    quit(0)
