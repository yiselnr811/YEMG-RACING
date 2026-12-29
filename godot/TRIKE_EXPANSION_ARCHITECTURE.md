# TRIKE expansion foundation

## Scope of this branch
This branch adds the first offline-first progression slice without replacing the existing Godot race world:
- Independent local Chavitos profile and append-only local transaction history.
- Starter card collection for vehicles and components.
- Local-only prediction market engine with locked stakes, idempotent operations, one-time resolution and refunds.
- Automated Godot smoke test for the above.

## Trust boundaries
The offline profile is intentionally device-local and editable by the device owner. It is suitable only for non-transferable progression and local challenges. It is never authoritative for online balance, ownership, race results, or server-side wagers.

Online Chavitos, cards, listings, trades, referrals, prediction positions and race results require authenticated server APIs, database transactions, anti-replay keys and server-verified race results. The database migration under backend/supabase/migrations is a deployment-ready schema proposal, not a deployed service. No existing Supabase project was identified as a dedicated TRIKE backend, so no project was modified and no paid resource was provisioned.

## Economy rules
- Offline and online balances are separate ledgers and must never be merged.
- No conversion to money, withdrawals, deposits, crypto, NFT or external transfers.
- Online mutations are server-only; never trust balances, inventory, client odds or client-submitted results.
- Prediction markets close before resolution. Stakes are locked while open; only one resolution is accepted. If there are no winning positions, stakes are refunded. Otherwise 95% of the pool is distributed proportionally and rounding dust is retained by the virtual sink.
- Card rarity is collectible metadata only. It must not confer hidden competitive advantage.

## Current online boundary
The game already contains ENet/Wi-Fi Direct/LAN transport for race sessions. That is peer networking, not a secure internet backend. Do not expose economy or prediction RPCs over peer-host authority. A dedicated authenticated backend and server-side race-result verification are still required before online economic features can be enabled.
