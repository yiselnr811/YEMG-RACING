extends Control
## Geographic Cuba overview and real Havana route locator.
var _data: Dictionary = {}

func _ready() -> void:
    custom_minimum_size = Vector2(560.0, 240.0)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    var file := FileAccess.open("res://assets/geography/cuba_overview.json", FileAccess.READ)
    if file != null:
        var parsed: Variant = JSON.parse_string(file.get_as_text())
        if parsed is Dictionary:
            _data = parsed
    queue_redraw()

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.075, 0.13, 0.98))
    if _data.is_empty():
        draw_string(ThemeDB.fallback_font, Vector2(24.0, 36.0), "MAPA DE CUBA NO DISPONIBLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
        return

    var rings: Array = _data.get("outline", [])
    var min_lon := INF
    var max_lon := -INF
    var min_lat := INF
    var max_lat := -INF
    for ring in rings:
        for point in ring:
            min_lon = minf(min_lon, float(point[0]))
            max_lon = maxf(max_lon, float(point[0]))
            min_lat = minf(min_lat, float(point[1]))
            max_lat = maxf(max_lat, float(point[1]))

    var mean_lat := deg_to_rad((min_lat + max_lat) * 0.5)
    var cos_lat := cos(mean_lat)
    var area := Rect2(Vector2(22.0, 28.0), size - Vector2(44.0, 56.0))
    var projected_width := (max_lon - min_lon) * cos_lat
    var projected_height := max_lat - min_lat
    var scale := minf(area.size.x / projected_width, area.size.y / projected_height)
    var map_size := Vector2(projected_width * scale, projected_height * scale)
    var map_origin := area.position + Vector2((area.size.x - map_size.x) * 0.5, (area.size.y - map_size.y) * 0.5)

    for ring in rings:
        var polygon := PackedVector2Array()
        for point in ring:
            polygon.append(_project_geo(point, min_lon, min_lat, scale, cos_lat, map_origin))
        if polygon.size() >= 3:
            draw_colored_polygon(polygon, Color(0.20, 0.48, 0.37, 1.0))
            var closed_line := polygon.duplicate()
            closed_line.append(polygon[0])
            draw_polyline(closed_line, Color(0.73, 0.86, 0.68, 1.0), 1.8, true)

    var havana: Array = _data.get("havana_marker", [-82.3666, 23.1353])
    var marker := _project_geo(havana, min_lon, min_lat, scale, cos_lat, map_origin)
    draw_circle(marker, 7.0, Color(1.0, 0.24, 0.12, 1.0))
    draw_arc(marker, 12.0, 0.0, TAU, 36, Color(1.0, 0.88, 0.72, 0.95), 2.0, true)
    draw_string(ThemeDB.fallback_font, marker + Vector2(12.0, -10.0), "LA HABANA", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.94, 0.83, 1.0))

    draw_string(ThemeDB.fallback_font, Vector2(20.0, 20.0), "CUBA · MAPA GEOGRÁFICO", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.90, 0.95, 1.0, 1.0))
    _draw_havana_route_inset()
    draw_string(ThemeDB.fallback_font, Vector2(20.0, size.y - 8.0), "© OpenStreetMap contributors · ODbL 1.0", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.78, 0.84, 0.90, 0.85))

func _project_geo(point: Array, min_lon: float, min_lat: float, scale: float, cos_lat: float, origin: Vector2) -> Vector2:
    var x := (float(point[0]) - min_lon) * cos_lat * scale
    var y := (maxf(_max_lat(), float(point[1])) - float(point[1])) * scale
    return origin + Vector2(x, y)

func _max_lat() -> float:
    var highest := -INF
    for ring in _data.get("outline", []):
        for point in ring:
            highest = maxf(highest, float(point[1]))
    return highest

func _draw_havana_route_inset() -> void:
    var route: Array = _data.get("havana_route", [])
    if route.size() < 3:
        return
    var inset := Rect2(Vector2(size.x - 206.0, size.y - 116.0), Vector2(188.0, 94.0))
    draw_rect(inset, Color(0.015, 0.035, 0.06, 0.98), true)
    draw_rect(inset, Color(0.88, 0.91, 0.94, 0.72), false, 1.0)
    var min_x := INF
    var max_x := -INF
    var min_y := INF
    var max_y := -INF
    for point in route:
        min_x = minf(min_x, float(point[0]))
        max_x = maxf(max_x, float(point[0]))
        min_y = minf(min_y, float(point[1]))
        max_y = maxf(max_y, float(point[1]))
    var route_points := PackedVector2Array()
    for point in route:
        var x := (float(point[0]) - min_x) / maxf(0.000001, max_x - min_x)
        var y := (max_y - float(point[1])) / maxf(0.000001, max_y - min_y)
        route_points.append(inset.position + Vector2(12.0 + x * 164.0, 25.0 + y * 52.0))
    draw_polyline(route_points, Color(1.0, 0.30, 0.16, 1.0), 2.8, true)
    draw_string(ThemeDB.fallback_font, inset.position + Vector2(8.0, 15.0), "CIRCUITO · LA HABANA", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.96, 1.0, 1.0))
