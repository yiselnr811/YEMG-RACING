extends SceneTree

const PROFILE_SCRIPT = preload("res://scripts/trike_offline_profile.gd")

func _initialize() -> void:
    call_deferred("_run")

func _fail(message: String) -> void:
    push_error("TRIKE_OFFLINE_ECONOMY_FAIL: " + message)
    quit(1)

func _run() -> void:
    var profile = PROFILE_SCRIPT.new()
    profile.save_path = "user://trike_offline_economy_smoke.json"
    if FileAccess.file_exists(profile.save_path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(profile.save_path))
    profile.load_profile()
    if profile.balance != 250:
        _fail("El bono inicial independiente debe ser 250 Chavitos.")
        return
    if profile.get_collection().size() != 2:
        _fail("El perfil inicial debe incluir dos cartas de bienvenida.")
        return
    if not profile.award_chavitos(40, "Prueba de recompensa", "smoke:reward:1"):
        _fail("No se pudo acreditar una recompensa local.")
        return
    if profile.award_chavitos(40, "Repetición", "smoke:reward:1"):
        _fail("Se aceptó dos veces la misma operación idempotente.")
        return
    if not profile.spend_chavitos(20, "Prueba de compra", "smoke:spend:1"):
        _fail("No se pudo realizar un gasto válido.")
        return
    if profile.spend_chavitos(999999, "Saldo insuficiente", "smoke:spend:2"):
        _fail("Se permitió un saldo negativo.")
        return
    var market_id := "smoke_market_001"
    var close_at := int(Time.get_unix_time_from_system()) + 2
    if not profile.create_local_market(market_id, "¿El tiempo será menor a 180 segundos?", ["UNDER_180","OVER_180"], close_at):
        _fail("No se pudo crear un mercado local.")
        return
    if not profile.place_local_prediction(market_id, "UNDER_180", 50, "smoke:prediction:1"):
        _fail("No se pudo bloquear la participación.")
        return
    var locked_balance: int = profile.balance
    if locked_balance != 220:
        _fail("El importe apostado no quedó bloqueado.")
        return
    await create_timer(2.2).timeout
    if not profile.resolve_local_market(market_id, "UNDER_180", "local_result:smoke:001"):
        _fail("No se pudo resolver el mercado con resultado local.")
        return
    if profile.balance <= locked_balance:
        _fail("No se acreditó el premio al resultado ganador.")
        return
    if profile.resolve_local_market(market_id, "UNDER_180", "local_result:smoke:001"):
        _fail("Se permitió resolver dos veces el mismo mercado.")
        return
    var restored = PROFILE_SCRIPT.new()
    restored.save_path = profile.save_path
    restored.load_profile()
    if restored.balance != profile.balance or restored.get_collection().size() != 2:
        _fail("El saldo o inventario no sobrevivió a la recarga del perfil.")
        return
    print("TRIKE_OFFLINE_ECONOMY_OK: wallet, idempotency, cards, locked stakes, resolution, persistence")
    quit(0)
