extends RefCounted
class_name TrikeMobileGraphics

# Three deterministic presets for Godot 4.4.1 Compatibility renderer.
# These settings avoid Forward+/Vulkan-only effects and are safe for Android 9+.

const PRESET_ORDER := ["rendimiento", "equilibrado", "calidad"]
const PRESETS := {
    "rendimiento": {
        "label": "RENDIMIENTO",
        "shadow_enabled": false,
        "shadow_distance": 28.0,
        "fog_enabled": false,
        "fog_density": 0.0005,
        "ambient_energy": 0.72,
        "rain_amount": 45
    },
    "equilibrado": {
        "label": "EQUILIBRADO",
        "shadow_enabled": true,
        "shadow_distance": 42.0,
        "fog_enabled": true,
        "fog_density": 0.00065,
        "ambient_energy": 0.78,
        "rain_amount": 90
    },
    "calidad": {
        "label": "CALIDAD",
        "shadow_enabled": true,
        "shadow_distance": 58.0,
        "fog_enabled": true,
        "fog_density": 0.0008,
        "ambient_energy": 0.82,
        "rain_amount": 135
    }
}
const SETTINGS_PATH := "user://trike_graphics.cfg"


static func default_preset() -> String:
    # The Redmi Note 9 class of device should start with a stable balanced preset.
    return "equilibrado" if OS.has_feature("mobile") else "calidad"


static func normalize_preset(value: String) -> String:
    return value if PRESETS.has(value) else default_preset()


static func get_preset(value: String) -> Dictionary:
    return PRESETS[normalize_preset(value)].duplicate(true)


static func load_preset() -> String:
    var config := ConfigFile.new()
    var err := config.load(SETTINGS_PATH)
    if err != OK:
        return default_preset()
    return normalize_preset(str(config.get_value("graphics", "preset", default_preset())))


static func save_preset(value: String) -> void:
    var config := ConfigFile.new()
    config.load(SETTINGS_PATH)
    config.set_value("graphics", "preset", normalize_preset(value))
    config.save(SETTINGS_PATH)


static func apply(world_environment: WorldEnvironment, sun: DirectionalLight3D, value: String) -> void:
    var preset := get_preset(value)
    if world_environment != null and world_environment.environment != null:
        var env := world_environment.environment
        env.fog_enabled = bool(preset.fog_enabled)
        env.fog_density = float(preset.fog_density)
        env.ambient_light_energy = float(preset.ambient_energy)
    if sun != null:
        sun.shadow_enabled = bool(preset.shadow_enabled)
        sun.directional_shadow_max_distance = float(preset.shadow_distance)
