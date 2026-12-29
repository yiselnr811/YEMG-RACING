extends Control
## Analog touch steering wheel for TRIKE's mobile driving HUD.
signal steering_changed(value: float)

var _touch_index := -1
var _mouse_held := false
var _value := 0.0

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    custom_minimum_size = Vector2(132.0, 132.0)
    queue_redraw()

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed and _touch_index == -1:
            _touch_index = event.index
            _update_steering(event.position)
            accept_event()
        elif not event.pressed and event.index == _touch_index:
            _touch_index = -1
            _set_value(0.0)
            accept_event()
    elif event is InputEventScreenDrag and event.index == _touch_index:
        _update_steering(event.position)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        _mouse_held = event.pressed
        if _mouse_held:
            _update_steering(event.position)
        else:
            _set_value(0.0)
        accept_event()
    elif event is InputEventMouseMotion and _mouse_held:
        _update_steering(event.position)
        accept_event()

func _update_steering(point: Vector2) -> void:
    var center := size * 0.5
    var usable_half_width := maxf(1.0, size.x * 0.40)
    var raw := clampf((point.x - center.x) / usable_half_width, -1.0, 1.0)
    if absf(raw) < 0.07:
        raw = 0.0
    _set_value(raw)

func _set_value(next_value: float) -> void:
    _value = next_value
    steering_changed.emit(_value)
    queue_redraw()

func reset_steering() -> void:
    _touch_index = -1
    _mouse_held = false
    _set_value(0.0)

func _draw() -> void:
    var center := size * 0.5
    var radius := minf(size.x, size.y) * 0.46
    draw_circle(center + Vector2(0.0, 3.0), radius, Color(0.0, 0.0, 0.0, 0.30))
    draw_circle(center, radius, Color(0.035, 0.075, 0.12, 0.78))
    draw_arc(center, radius * 0.91, 0.0, TAU, 64, Color(0.76, 0.86, 0.94, 0.92), maxf(3.0, radius * 0.075), true)
    draw_arc(center, radius * 0.72, 0.0, TAU, 48, Color(0.35, 0.53, 0.68, 0.68), 2.0, true)
    var rotation := _value * 0.82
    for spoke in range(3):
        var angle := rotation + float(spoke) * TAU / 3.0 - PI * 0.5
        var direction := Vector2(cos(angle), sin(angle))
        draw_line(center + direction * radius * 0.18, center + direction * radius * 0.78, Color(0.88, 0.93, 0.98, 0.95), maxf(4.0, radius * 0.10), true)
    draw_circle(center, radius * 0.22, Color(0.10, 0.19, 0.28, 0.98))
    draw_arc(center, radius * 0.22, 0.0, TAU, 32, Color(0.87, 0.93, 0.98, 0.95), 2.0, true)
    draw_string(ThemeDB.fallback_font, center + Vector2(-radius * 0.34, radius * 0.62), "DIRECCIÓN", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 1.0, 1.0, 0.88))
