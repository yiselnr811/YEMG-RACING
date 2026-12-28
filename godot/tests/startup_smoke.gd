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
    # Exercise actual HUD Button signals, not only the underlying methods.
    var hud_buttons := world.find_children("*", "Button", true, false)
    var button_labels: Dictionary = {}
    for hud_button in hud_buttons:
        button_labels[(hud_button as Button).text] = hud_button
    for required_label in ["LIBRE", "RESET", "PERSONALIZAR PINTURA", "DESAFÍO DIARIO"]:
        if not button_labels.has(required_label):
            _fail("Falta el botón visible del HUD: " + required_label)
            return
    var vehicle_picker := world.find_child("VehiclePicker", true, false) as OptionButton
    var track_picker := world.find_child("TrackPicker", true, false) as OptionButton
    if vehicle_picker == null or vehicle_picker.item_count != 4:
        _fail("El selector no muestra los cuatro triciclos cubanos.")
        return
    if track_picker == null or track_picker.item_count != 1:
        _fail("El selector debe mostrar únicamente la ruta OSM verificada disponible.")
        return
    if not ResourceLoader.exists("res://assets/branding/trike-logo.png"):
        _fail("No está incorporado el logotipo oficial de TRIKE.")
        return
    var logo := world.find_child("TRIKE_Official_Logo", true, false) as TextureRect
    if logo == null or logo.texture == null:
        _fail("El logotipo oficial no aparece en la interfaz.")
        return
    vehicle_picker.select(2)
    vehicle_picker.item_selected.emit(2)
    if int(world.get("vehicle_index")) != 2:
        _fail("El selector no permite elegir directamente el triciclo eléctrico.")
        return
    track_picker.select(0)
    track_picker.item_selected.emit(0)
    if int(world.get("track_index")) != 0:
        _fail("El selector no permite elegir la ruta de La Habana.")
        return
    var initial_paint := int(world.get("paint_index"))
    (button_labels["PERSONALIZAR PINTURA"] as Button).emit_signal("pressed")
    if int(world.get("paint_index")) != (initial_paint + 1) % 7:
        _fail("El botón de pintura no cambia el acabado.")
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
    # New native multi-touch controls: validate actual TouchScreenButton nodes,
    # their InputMap actions, touch areas, and independent simultaneous actions.
    var drive_buttons := world.get_tree().get_nodes_in_group("touch_drive_buttons")
    if drive_buttons.size() != 5:
        _fail("El nuevo sistema no creó exactamente cinco TouchScreenButton.")
        return
    var expected_actions := {
        "steer_left":"yemg_steer_left",
        "steer_right":"yemg_steer_right",
        "throttle":"yemg_throttle",
        "brake":"yemg_brake",
        "nitro":"yemg_nitro"
    }
    var found_actions: Dictionary = {}
    for node in drive_buttons:
        if not node is TouchScreenButton:
            _fail("Un control de conducción no es TouchScreenButton nativo.")
            return
        var action_name := (node as TouchScreenButton).action
        found_actions[action_name] = true
        if not InputMap.has_action(action_name):
            _fail("Falta la acción InputMap: " + action_name)
            return
        if (node as TouchScreenButton).shape == null:
            _fail("Un botón táctil no tiene área de pulsación.")
            return
        if not node.has_meta("drive_field"):
            _fail("Un botón táctil no tiene su identificador.")
            return
    for field in expected_actions:
        if not found_actions.has(expected_actions[field]):
            _fail("Falta el control táctil: " + field)
            return
    # Input actions must remain independently held: releasing steering cannot
    # cancel throttle when two fingers are touching two different controls.
    Input.action_press("yemg_throttle")
    Input.action_press("yemg_steer_right")
    if not Input.is_action_pressed("yemg_throttle") or not Input.is_action_pressed("yemg_steer_right"):
        _fail("No se pueden mantener acelerador y giro simultáneamente.")
        return
    Input.action_release("yemg_steer_right")
    if not Input.is_action_pressed("yemg_throttle") or Input.is_action_pressed("yemg_steer_right"):
        _fail("Liberar el giro cancela incorrectamente el acelerador.")
        return
    Input.action_release("yemg_throttle")
    Input.action_press("yemg_throttle")
    Input.action_press("yemg_steer_left")
    if not Input.is_action_pressed("yemg_throttle") or not Input.is_action_pressed("yemg_steer_left"):
        _fail("No se pueden mantener acelerador e izquierda simultáneamente.")
        return
    Input.action_release("yemg_steer_left")
    Input.action_release("yemg_throttle")
    # Exercise the real vehicle physics path with throttle and steering held
    # at the same time, rather than testing only UI bookkeeping.
    Input.action_press("yemg_throttle")
    Input.action_press("yemg_steer_right")
    for _frame in range(24):
        await physics_frame
    if float(world.get("steering")) <= 0.05:
        _fail("La dirección derecha no llega al modelo físico del vehículo.")
        return
    if float(world.get("speed_kmh")) <= 0.5:
        _fail("El acelerador no mueve el vehículo mientras se gira.")
        return
    Input.action_release("yemg_steer_right")
    if not Input.is_action_pressed("yemg_throttle"):
        _fail("La liberación de giro interrumpió el acelerador.")
        return
    Input.action_release("yemg_throttle")
    var road_body: StaticBody3D = world.get("road_root").get_node_or_null("SolidRoadCollision")
    if road_body == null or road_body.get_child_count() < world.get("track_samples").size() - 2:
        _fail("La pista no generó una base física sólida y continua.")
        return

    # Verify all four Cuban tricycle GLBs are imported and selectable.
    var tricycle_assets := [
        "res://assets/vehicles/bicitaxi_clasico.glb",
        "res://assets/vehicles/mototriciclo_cubano.glb",
        "res://assets/vehicles/triciclo_electrico_solar.glb",
        "res://assets/vehicles/ecotaxi_cubano.glb"
    ]
    for trike_index in range(tricycle_assets.size()):
        if not ResourceLoader.exists(tricycle_assets[trike_index]) or ResourceLoader.load(tricycle_assets[trike_index]) == null:
            _fail("No se pudo importar el GLB del triciclo: " + tricycle_assets[trike_index])
            return
        world.set("vehicle_index", trike_index)
        world.call("_spawn_vehicle")
        await process_frame
        if world.get("vehicle_body").get_node_or_null("ExternalGLB") == null:
            _fail("El GLB no se integró al triciclo " + str(trike_index))
            return
        if world.get("wheel_nodes").size() != 3:
            _fail("El triciclo no conserva tres puntos de rueda en la física.")
            return

    # Exercise all four Cuban tricycle selections and the single currently validated OSM route.
    for _vehicle in range(4):
        world.call("_next_vehicle")
        await process_frame
    world.call("_next_track")
    await process_frame
    if int(world.get("track_index")) != 0:
        _fail("El selector sale de la única ruta OSM disponible.")
        return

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

    if world.get("vehicle_index") < 0 or world.get("vehicle_index") >= 4:
        _fail("El selector permite salir del catálogo exclusivo de triciclos.")
        return
    print("TRIKE_SMOKE_OK: escena, botones, cuatro triciclos GLB, ruta OSM de La Habana, IA offline y récord local.")
    quit(0)
