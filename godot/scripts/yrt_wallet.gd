extends RefCounted
class_name YRTWallet

## Local-only YRT ledger. No blockchain, purchases, withdrawals or real-money value.
const SAVE_PATH := "user://yrt_wallet_v1.json"
const STARTING_BALANCE := 100
const MAX_LEDGER_ENTRIES := 60
const MAX_TRANSACTION := 100000

var balance: int = 0
var ledger: Array[Dictionary] = []
var _processed_sources: Dictionary = {}

func load_wallet() -> void:
    balance = 0
    ledger.clear()
    _processed_sources.clear()
    if not FileAccess.file_exists(SAVE_PATH):
        _save()
        earn(STARTING_BALANCE, "Bono de bienvenida", "system:welcome")
        return
    var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if typeof(parsed) != TYPE_DICTIONARY:
        return
    var data: Dictionary = parsed
    balance = clampi(int(data.get("balance", 0)), 0, 2147483647)
    var saved_sources: Variant = data.get("processed_sources", {})
    if saved_sources is Dictionary:
        _processed_sources = saved_sources.duplicate(true)
    var entries: Variant = data.get("ledger", [])
    if entries is Array:
        for item in entries:
            if item is Dictionary:
                var entry: Dictionary = item
                var amount := int(entry.get("amount", 0))
                var kind := str(entry.get("kind", ""))
                var source := str(entry.get("source", ""))
                if amount > 0 and amount <= MAX_TRANSACTION and kind in ["earn", "spend"]:
                    ledger.append(entry.duplicate(true))
                    if not source.is_empty():
                        _processed_sources[source] = true
        if ledger.size() > MAX_LEDGER_ENTRIES:
            ledger = ledger.slice(0, MAX_LEDGER_ENTRIES)
    _save()

func earn(amount: int, reason: String, source_id: String) -> bool:
    if amount <= 0 or amount > MAX_TRANSACTION or reason.strip_edges().is_empty() or source_id.strip_edges().is_empty():
        return false
    if _processed_sources.has(source_id):
        return false
    balance += amount
    _record("earn", amount, reason, source_id)
    return true

func spend(amount: int, reason: String, source_id: String) -> bool:
    if amount <= 0 or amount > MAX_TRANSACTION or reason.strip_edges().is_empty() or source_id.strip_edges().is_empty():
        return false
    if _processed_sources.has(source_id) or balance < amount:
        return false
    balance -= amount
    _record("spend", amount, reason, source_id)
    return true

func get_recent_transactions(limit: int = 12) -> Array[Dictionary]:
    return ledger.slice(0, clampi(limit, 0, MAX_LEDGER_ENTRIES))

func _record(kind: String, amount: int, reason: String, source_id: String) -> void:
    ledger.push_front({
        "kind": kind,
        "amount": amount,
        "reason": reason.strip_edges(),
        "source": source_id,
        "timestamp": int(Time.get_unix_time_from_system())
    })
    _processed_sources[source_id] = true
    if ledger.size() > MAX_LEDGER_ENTRIES:
        ledger.resize(MAX_LEDGER_ENTRIES)
        _rebuild_source_index()
    _save()

func _rebuild_source_index() -> void:
    _processed_sources.clear()
    for entry in ledger:
        _processed_sources[str(entry.get("source", ""))] = true

func _save() -> void:
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        push_warning("YRT: no se pudo guardar la billetera local.")
        return
    file.store_string(JSON.stringify({"version": 1, "balance": balance, "ledger": ledger, "processed_sources": _processed_sources}))
