extends SceneTree

const MOBILE_GRAPHICS = preload("res://scripts/trike_mobile_graphics.gd")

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
    # Validate Android graphics presets and safe fallback behavior.
    for preset_name in ["rendimiento", "equilibrado", "calidad"]:
        var preset: Dictionary = MOBILE_GRAPHICS.get_preset(preset_name)
        if not preset.has("shadow_enabled") or not preset.has("shadow_distance") or not preset.has("rain_amount"):
            _fail("El perfil gráfico móvil está incompleto: " + preset_name)
            return
    if MOBILE_GRAPHICS.normalize_preset("perfil_inexistente") not in ["rendimiento", "equilibrado", "calidad"]:
        _fail("El perfil gráfico no recupera un valor seguro.")
        return
    var graphics_button := world.find_child("GraphicsQualityButton", true, false) as Button
    if graphics_button == null:
        _fail("No aparece el selector de calidad gráfica móvil.")
        return
    var initial_graphics := str(world.get("graphics_preset"))
    graphics_button.emit_signal("pressed")
    if str(world.get("graphics_preset")) == initial_graphics:
        _fail("El selector no cambia el perfil gráfico.")
        return
    if MOBILE_GRAPHICS.load_preset() != str(world.get("graphics_preset")):
        _fail("El perfil gráfico seleccionado no se persiste.")
        return
    MOBILE_GRAPHICS.save_preset(initial_graphics)
    world.set("graphics_preset", initial_graphics)
    world.call("_apply_mobile_graphics_profile")

    var route_file := FileAccess.open("res://assets/geography/havana_centro_route.json", FileAccess.READ)
    var route_data: Variant = JSON.parse_string(route_file.get_as_text()) if route_file != null else null
    if not route_data is Dictionary or not route_data.has("points_local_m") or route_data["points_local_m"].size() < 10:
        _fail("La geometría OSM de La Habana está ausente o incompleta.")
        return
    if str(route_data.get("status", "")) != "osm_gis_candidate_pending_gameplay_validation":
        _fail("La ruta no conserva su estado de validación GIS.")
        return
    var first_local_point: Array = route_data["points_local_m"][0]
    if absf(float(first_local_point[0])) < 300.0:
        _fail("La prueba no está ejercitando el origen UTM local fuera del antiguo límite arbitrario.")
        return
    if float(route_data.get("length_m", 0.0)) < 1000.0 or float(route_data.get("length_m", 0.0)) > 3000.0:
        _fail("La longitud declarada de la ruta OSM no es coherente.")
        return
    var map_file := FileAccess.open("res://assets/geography/cuba_overview.json", FileAccess.READ)
    var map_data: Variant = JSON.parse_string(map_file.get_as_text()) if map_file != null else null
    if not map_data is Dictionary or map_data.get("outline", []).is_empty() or map_data.get("havana_route", []).size() < 10:
        _fail("El mapa geográfico de Cuba no contiene el contorno y la ruta de La Habana.")
        return
    var map_button := world.find_child("CubaMapButton", true, false) as Button
    var map_panel := world.find_child("CubaGeographicMapPanel", true, false) as PanelContainer
    var map_view := world.find_child("CubaOverviewMap", true, false) as Control
    if map_button == null or map_panel == null or map_view == null:
        _fail("No se creó el panel interactivo del mapa de Cuba.")
        return
    map_button.emit_signal("pressed")
    if not map_panel.visible:
        _fail("El botón MAPA DE CUBA no abre el mapa.")
        return
    map_button.emit_signal("pressed")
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
    # Confirm the playable road contains real direction changes and the
    # steering physics produces opposite, non-zero yaw rates for left/right.
    var route_turns := 0
    var route_samples: Array = world.get("track_samples")
    for sample_index in range(route_samples.size()):
        var before: Vector3 = route_samples[(sample_index - 1 + route_samples.size()) % route_samples.size()]
        var current: Vector3 = route_samples[sample_index]
        var after: Vector3 = route_samples[(sample_index + 1) % route_samples.size()]
        var incoming := Vector2(current.x - before.x, current.z - before.z).normalized()
        var outgoing := Vector2(after.x - current.x, after.z - current.z).normalized()
        if incoming.length() > 0.9 and outgoing.length() > 0.9:
            if acos(clampf(incoming.dot(outgoing), -1.0, 1.0)) > deg_to_rad(8.0):
                route_turns += 1
    if route_turns < 3:
        _fail("La geometría de la pista no contiene al menos tres curvas reales.")
        return
    var left_yaw_rate: float = world.call("_calculate_target_yaw_rate", -1.0, 12.0, 1.18)
    var right_yaw_rate: float = world.call("_calculate_target_yaw_rate", 1.0, 12.0, 1.18)
    if left_yaw_rate <= 0.1 or right_yaw_rate >= -0.1:
        _fail("La física no genera giro efectivo y opuesto para izquierda/derecha.")
        return
    if world.get("road_root").get_child_count() < 50:
        _fail("La pista no generó los bordes, barreras y elementos visuales.")
        return
    var scenery_mesh_nodes: int = (world.get("road_root") as Node).find_children("*", "MeshInstance3D", true, false).size()
    if scenery_mesh_nodes > 500:
        _fail("El escenario supera el presupuesto de 500 MeshInstance3D para Android: " + str(scenery_mesh_nodes))
        return
    if world.get("wheel_nodes").size() < 2:
        _fail("No se generaron las ruedas del vehículo.")
        return
    # Validate the new mobile layout: two direction buttons, two pedal controls,
    # and one dedicated nitro button. No steering wheel is allowed.
    var drive_buttons := world.get_tree().get_nodes_in_group("touch_drive_buttons")
    if drive_buttons.size() != 5:
        _fail("El HUD debe crear cinco controles táctiles: izquierda, derecha, freno, acelerador y nitro.")
        return
    var expected_actions := [
        "yemg_steer_left",
        "yemg_steer_right",
        "yemg_brake",
        "yemg_throttle",
        "yemg_nitro"
    ]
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
            _fail("Un control táctil no tiene área de pulsación.")
            return
    for action_name in expected_actions:
        if not found_actions.has(action_name):
            _fail("Falta el control táctil: " + action_name)
            return
    if world.find_child("VirtualSteeringWheel", true, false) != null:
        _fail("El HUD todavía contiene un volante virtual.")
        return

    # Exercise the actual physics path: hold accelerator and left direction,
    # then right direction, while verifying throttle remains independently held.
    Input.action_press("yemg_throttle")
    Input.action_press("yemg_steer_left")
    if not Input.is_action_pressed("yemg_throttle") or not Input.is_action_pressed("yemg_steer_left"):
        _fail("Los botones de acelerador e izquierda no mantienen su pulsación.")
        return
    for _frame in range(24):
        await physics_frame
    if float(world.get("steering")) >= -0.05:
        _fail("El botón izquierdo no transmite el giro a la física.")
        return
    if float(world.get("speed_kmh")) <= 0.5:
        _fail("El acelerador no mueve el vehículo mientras se gira a la izquierda.")
        return
    Input.action_release("yemg_steer_left")
    Input.action_press("yemg_steer_right")
    if not Input.is_action_pressed("yemg_throttle"):
        _fail("Soltar izquierda interrumpió el acelerador multitáctil.")
        return
    for _frame in range(30):
        await physics_frame
    if float(world.get("steering")) <= 0.05:
        _fail("El botón derecho no transmite el giro a la física.")
        return
    Input.action_release("yemg_steer_right")
    Input.action_release("yemg_throttle")
    for action_name in ["yemg_brake", "yemg_nitro"]:
        Input.action_press(action_name)
        if not Input.is_action_pressed(action_name):
            _fail("El control no mantiene la pulsación: " + action_name)
            return
        Input.action_release(action_name)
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
        if world.get("external_wheel_pivots").size() != 3:
            _fail("El GLB optimizado no conserva los tres pivotes de rueda animables.")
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
