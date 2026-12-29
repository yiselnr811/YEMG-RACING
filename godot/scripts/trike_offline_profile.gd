extends RefCounted
class_name TRIKEOfflineProfile

## Offline-only progression. This profile is never authoritative for online balances.
const PROFILE_VERSION := 1
const STARTING_CHAVITOS := 250
const MAX_TRANSACTION := 100000
const MAX_LEDGER_ENTRIES := 100
const MAX_POSITIONS_PER_MARKET := 100

const CARD_CATALOG := {
    "vehicle_bicitaxi_clasico": {"name":"Bicitaxi clásico","category":"VEHÍCULO","rarity":"COMÚN","description":"El triciclo tradicional de las calles cubanas.","stats":{"handling":72,"speed":58}},
    "vehicle_mototriciclo_cubano": {"name":"Mototriciclo cubano","category":"VEHÍCULO","rarity":"POCO COMÚN","description":"Motor y estructura para recorridos urbanos.","stats":{"handling":68,"speed":76}},
    "vehicle_electrico_solar": {"name":"Triciclo eléctrico solar","category":"VEHÍCULO","rarity":"ESPECIAL","description":"Movilidad eléctrica con identidad cubana.","stats":{"handling":82,"speed":64}},
    "vehicle_ecotaxi": {"name":"Ecotaxi cubano","category":"VEHÍCULO","rarity":"POCO COMÚN","description":"Diseñado para transportar pasajeros por la ciudad.","stats":{"handling":75,"speed":61}},
    "part_rueda_16": {"name":"Rueda urbana 16 pulgadas","category":"COMPONENTE","rarity":"COMÚN","description":"Componente de colección; no concede ventaja automática.","stats":{"durability":70}},
    "part_motor_125": {"name":"Motor 125 cc","category":"COMPONENTE","rarity":"COMÚN","description":"Pieza histórica de colección.","stats":{"durability":65}},
    "cuba_habana": {"name":"Serie La Habana","category":"SERIE CUBANA","rarity":"ESPECIAL","description":"Colección inspirada en la capital cubana.","stats":{}},
    "season_isla_01": {"name":"Isla en 3 ruedas · Temporada 1","category":"TEMPORADA","rarity":"LIMITADA","description":"Primera serie de TRIKE.","stats":{}}
}

var save_path := "user://trike_offline_profile_v1.json"
var balance: int = 0
var ledger: Array[Dictionary] = []
var inventory: Dictionary = {}
var markets: Dictionary = {}
var processed_sources: Dictionary = {}
var profile_ready := false

func load_profile() -> void:
    balance = 0
    ledger.clear()
    inventory.clear()
    markets.clear()
    processed_sources.clear()
    profile_ready = false
    if FileAccess.file_exists(save_path):
        var file := FileAccess.open(save_path, FileAccess.READ)
        if file == null:
            push_warning("TRIKE offline profile: no se pudo leer el perfil.")
            return
        var parsed: Variant = JSON.parse_string(file.get_as_text())
        if not parsed is Dictionary or int(parsed.get("version", 0)) != PROFILE_VERSION:
            push_warning("TRIKE offline profile: versión o formato no válido; se conserva el archivo y se inicia un perfil nuevo.")
            return
        balance = maxi(0, int(parsed.get("balance", 0)))
        var saved_ledger: Variant = parsed.get("ledger", [])
        if saved_ledger is Array:
            for item in saved_ledger:
                if item is Dictionary:
                    ledger.append(item.duplicate(true))
        var saved_inventory: Variant = parsed.get("inventory", {})
        if saved_inventory is Dictionary:
            inventory = saved_inventory.duplicate(true)
        var saved_markets: Variant = parsed.get("markets", {})
        if saved_markets is Dictionary:
            markets = saved_markets.duplicate(true)
        var saved_sources: Variant = parsed.get("processed_sources", {})
        if saved_sources is Dictionary:
            processed_sources = saved_sources.duplicate(true)
        profile_ready = true
        _expire_abandoned_markets()
        _save()
        return
    profile_ready = true
    _apply_delta(STARTING_CHAVITOS, "BONUS", "Bono inicial de TRIKE", "profile:welcome:v1")
    grant_card("vehicle_bicitaxi_clasico", "profile:starter:bicitaxi")
    grant_card("part_rueda_16", "profile:starter:wheel")
    _save()

func award_chavitos(amount: int, reason: String, source_id: String) -> bool:
    if not profile_ready or amount <= 0 or amount > MAX_TRANSACTION or reason.strip_edges().is_empty():
        return false
    return _apply_delta(amount, "EARN", reason, source_id)

func spend_chavitos(amount: int, reason: String, source_id: String) -> bool:
    if not profile_ready or amount <= 0 or amount > MAX_TRANSACTION or balance < amount:
        return false
    return _apply_delta(-amount, "SPEND", reason, source_id)

func grant_card(card_id: String, source_id: String) -> bool:
    if not profile_ready or not CARD_CATALOG.has(card_id) or source_id.strip_edges().is_empty() or processed_sources.has(source_id):
        return false
    inventory[card_id] = int(inventory.get(card_id, 0)) + 1
    processed_sources[source_id] = true
    _record("CARD_GRANT", 0, str(CARD_CATALOG[card_id].name), source_id, {"card_id":card_id})
    _save()
    return true

func get_collection() -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for card_id in inventory.keys():
        var card: Dictionary = CARD_CATALOG.get(str(card_id), {})
        if card.is_empty() or int(inventory[card_id]) <= 0:
            continue
        var item := card.duplicate(true)
        item["card_id"] = str(card_id)
        item["quantity"] = int(inventory[card_id])
        result.append(item)
    result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("name","")) < str(b.get("name","")))
    return result

func create_local_market(market_id: String, question: String, outcomes: Array, close_at_unix: int) -> bool:
    if not profile_ready or market_id.strip_edges().is_empty() or question.strip_edges().is_empty() or markets.has(market_id):
        return false
    if outcomes.size() < 2 or outcomes.size() > 8 or close_at_unix <= int(Time.get_unix_time_from_system()):
        return false
    var normalized: Array[String] = []
    for value in outcomes:
        var outcome := str(value).strip_edges()
        if outcome.is_empty() or normalized.has(outcome):
            return false
        normalized.append(outcome)
    markets[market_id] = {
        "market_id":market_id,
        "question":question.strip_edges(),
        "outcomes":normalized,
        "status":"OPEN",
        "created_at":int(Time.get_unix_time_from_system()),
        "close_at":close_at_unix,
        "resolved_outcome":"",
        "resolution_ref":"",
        "positions":[]
    }
    _save()
    return true

func place_local_prediction(market_id: String, outcome: String, stake: int, prediction_id: String) -> bool:
    if not profile_ready or not markets.has(market_id) or prediction_id.strip_edges().is_empty():
        return false
    var market: Dictionary = markets[market_id]
    if str(market.get("status","")) != "OPEN" or int(Time.get_unix_time_from_system()) >= int(market.get("close_at",0)):
        return false
    if not market.get("outcomes", []).has(outcome) or stake <= 0 or stake > MAX_TRANSACTION or balance < stake:
        return false
    if processed_sources.has("prediction:" + prediction_id):
        return false
    var positions: Array = market.get("positions", [])
    if positions.size() >= MAX_POSITIONS_PER_MARKET:
        return false
    if not _apply_delta(-stake, "PREDICTION_STAKE", "Participación: " + str(market.get("question","")), "prediction:" + prediction_id):
        return false
    positions.append({"prediction_id":prediction_id,"outcome":outcome,"stake":stake,"status":"LOCKED","payout":0})
    market["positions"] = positions
    markets[market_id] = market
    _save()
    return true

func resolve_local_market(market_id: String, winning_outcome: String, local_result_ref: String) -> bool:
    if not profile_ready or not markets.has(market_id) or local_result_ref.strip_edges().is_empty():
        return false
    var market: Dictionary = markets[market_id]
    if str(market.get("status","")) != "OPEN" or not market.get("outcomes", []).has(winning_outcome):
        return false
    if int(Time.get_unix_time_from_system()) < int(market.get("close_at",0)):
        return false
    var positions: Array = market.get("positions", [])
    var total_pool := 0
    var winning_stake := 0
    for position in positions:
        total_pool += int(position.get("stake",0))
        if str(position.get("outcome","")) == winning_outcome:
            winning_stake += int(position.get("stake",0))
    if winning_stake == 0:
        for index in range(positions.size()):
            var item: Dictionary = positions[index]
            var stake := int(item.get("stake",0))
            if stake > 0:
                _apply_delta(stake, "PREDICTION_REFUND", "Mercado sin ganadores: devolución", "refund:" + market_id + ":" + str(item.get("prediction_id","")))
                item["status"] = "REFUNDED"
                item["payout"] = stake
                positions[index] = item
    else:
        var distributable := int(floor(float(total_pool) * 0.95))
        for index in range(positions.size()):
            var item: Dictionary = positions[index]
            var stake := int(item.get("stake",0))
            if str(item.get("outcome","")) == winning_outcome and stake > 0:
                var payout := int(floor(float(distributable) * float(stake) / float(winning_stake)))
                if payout > 0:
                    _apply_delta(payout, "PREDICTION_PAYOUT", "Premio de predicción local", "payout:" + market_id + ":" + str(item.get("prediction_id","")))
                item["status"] = "WON"
                item["payout"] = payout
            else:
                item["status"] = "LOST"
                item["payout"] = 0
            positions[index] = item
    market["positions"] = positions
    market["status"] = "RESOLVED"
    market["resolved_outcome"] = winning_outcome
    market["resolution_ref"] = local_result_ref
    market["resolved_at"] = int(Time.get_unix_time_from_system())
    markets[market_id] = market
    _save()
    return true

func cancel_local_market(market_id: String, reason: String) -> bool:
    if not markets.has(market_id):
        return false
    var market: Dictionary = markets[market_id]
    if str(market.get("status","")) != "OPEN":
        return false
    var positions: Array = market.get("positions", [])
    for index in range(positions.size()):
        var item: Dictionary = positions[index]
        var stake := int(item.get("stake",0))
        if stake > 0 and str(item.get("status","")) == "LOCKED":
            _apply_delta(stake, "PREDICTION_REFUND", reason, "refund:" + market_id + ":" + str(item.get("prediction_id","")))
            item["status"] = "REFUNDED"
            item["payout"] = stake
            positions[index] = item
    market["positions"] = positions
    market["status"] = "CANCELLED"
    market["resolved_at"] = int(Time.get_unix_time_from_system())
    markets[market_id] = market
    _save()
    return true

func get_recent_transactions(limit: int = 20) -> Array[Dictionary]:
    return ledger.slice(0, clampi(limit, 0, MAX_LEDGER_ENTRIES))

func get_wallet_summary() -> Dictionary:
    return {"balance":balance,"currency":"CHAVITOS","mode":"OFFLINE_LOCAL","transactions":ledger.size(),"cards":get_collection().size()}

func _apply_delta(delta: int, kind: String, reason: String, source_id: String) -> bool:
    if delta == 0 or source_id.strip_edges().is_empty() or processed_sources.has(source_id):
        return false
    if balance + delta < 0 or abs(delta) > MAX_TRANSACTION:
        return false
    balance += delta
    processed_sources[source_id] = true
    _record(kind, abs(delta), reason, source_id, {"balance_after":balance})
    _save()
    return true

func _record(kind: String, amount: int, reason: String, source_id: String, metadata: Dictionary = {}) -> void:
    ledger.push_front({"kind":kind,"amount":amount,"reason":reason,"source_id":source_id,"metadata":metadata.duplicate(true),"timestamp":int(Time.get_unix_time_from_system())})
    if ledger.size() > MAX_LEDGER_ENTRIES:
        ledger.resize(MAX_LEDGER_ENTRIES)

func _expire_abandoned_markets() -> void:
    var now := int(Time.get_unix_time_from_system())
    for market_id in markets.keys():
        var market: Dictionary = markets[market_id]
        if str(market.get("status","")) == "OPEN" and now > int(market.get("close_at",0)) + 86400:
            cancel_local_market(str(market_id), "Mercado local vencido: devolución automática")

func _save() -> void:
    var file := FileAccess.open(save_path, FileAccess.WRITE)
    if file == null:
        push_warning("TRIKE offline profile: no se pudo guardar el perfil local.")
        return
    file.store_string(JSON.stringify({"version":PROFILE_VERSION,"balance":balance,"ledger":ledger,"inventory":inventory,"markets":markets,"processed_sources":processed_sources}))
    file.close()
