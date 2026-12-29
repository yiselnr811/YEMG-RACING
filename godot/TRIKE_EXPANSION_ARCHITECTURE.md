# TRIKE expansion foundation

## Scope of this branch
This branch adds the first offline-first progression slice without replacing the existing Godot race world:
- Independent local Chavitos profile and append-only local transaction history.
- Starter card collection for vehicles and components.
- Local-only prediction market engine with locked stakes, idempotent operations, one-time resolution and refunds.
- Automated Godot smoke test for the above.

## Trust boundaries
The offline profile is intentionally device-local and editable by the device owner. It is suitable only for non-transferable progression and local challenges. It is never authoritative for online balance, ownership, race results, or server-side wagers.

Online Chavitos, cards, listings, trades, referrals, prediction positions and race results require authenticated server APIs, database transactions, anti-replay keys and server-verified race results. The database migrations under backend/supabase/migrations define player wallets, immutable ledger entries, cards, prediction markets, locked positions, listings, trades, one-level referral records and verified race results. The authenticated Edge Function under backend/supabase/functions/trike-api supports private wallet/card/market reads plus server-mediated prediction placement and card listing/trading. Its privileged mutations use a secret key held only in the Edge Function environment and restricted SQL RPCs. The migrations and function are committed source, not a deployed service. The connected Supabase projects were either paused or unrelated generic projects; none was clearly a dedicated TRIKE backend, so no project was modified and no paid resource was provisioned.

## Economy rules
- Offline and online balances are separate ledgers and must never be merged.
- No conversion to money, withdrawals, deposits, crypto, NFT or external transfers.
- Online mutations are server-only; never trust balances, inventory, client odds or client-submitted results.
- Prediction markets close before resolution. Stakes are locked while open; only one resolution is accepted. The online settlement RPC requires a server_verified race result whose payload matches the market and winning outcome. If there are no winning positions, stakes are refunded. Otherwise 95% of the pool is distributed proportionally and rounding dust is retained by the virtual sink.
- Online card listings escrow card quantities when listed; purchase and cancellation are atomic. A 5% marketplace sink is retained in the virtual economy. Every purchase and prediction uses idempotency keys bound to the request payload.
- Card rarity is collectible metadata only. It must not confer hidden competitive advantage.

## Current online boundary
The game already contains ENet/Wi-Fi Direct/LAN transport for race sessions. That is peer networking, not a secure internet backend. Do not expose economy or prediction RPCs over peer-host authority. A dedicated authenticated backend and server-side race-result verification are still required before online economic features can be enabled.
