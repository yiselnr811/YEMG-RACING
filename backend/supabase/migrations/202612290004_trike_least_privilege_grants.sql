-- Explicit least-privilege Data API grants and query indexes.
create index if not exists trike_positions_user_created_idx on public.trike_prediction_positions(user_id, created_at desc);
create index if not exists trike_listings_seller_status_idx on public.trike_card_listings(seller_id, status);
create index if not exists trike_trades_buyer_created_idx on public.trike_card_trades(buyer_id, created_at desc);
create index if not exists trike_trades_seller_created_idx on public.trike_card_trades(seller_id, created_at desc);
create index if not exists trike_referrals_inviter_created_idx on public.trike_referrals(inviter_id, created_at desc);

grant select on public.trike_cards_catalog to anon, authenticated;
grant select on public.trike_player_profiles, public.trike_wallets, public.trike_wallet_ledger,
  public.trike_player_cards, public.trike_prediction_markets, public.trike_prediction_positions,
  public.trike_card_listings, public.trike_card_trades, public.trike_referrals, public.trike_race_results
  to authenticated;

grant all privileges on public.trike_player_profiles, public.trike_wallets, public.trike_wallet_ledger,
  public.trike_cards_catalog, public.trike_player_cards, public.trike_prediction_markets,
  public.trike_prediction_positions, public.trike_card_listings, public.trike_card_trades,
  public.trike_referrals, public.trike_race_results to service_role;

revoke insert, update, delete, truncate, references, trigger on public.trike_player_profiles,
  public.trike_wallets, public.trike_wallet_ledger, public.trike_cards_catalog, public.trike_player_cards,
  public.trike_prediction_markets, public.trike_prediction_positions, public.trike_card_listings,
  public.trike_card_trades, public.trike_referrals, public.trike_race_results from anon, authenticated;

-- Clients can only read rows allowed by RLS. All economic writes go through the trusted server.
