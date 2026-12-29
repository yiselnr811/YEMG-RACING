\set ON_ERROR_STOP on

insert into auth.users(id) values
('00000000-0000-0000-0000-000000000001'),
('00000000-0000-0000-0000-000000000002')
on conflict do nothing;

select set_config('request.jwt.claim.role','service_role',false);
set role service_role;
select trike_private.trike_apply_wallet_delta('00000000-0000-0000-0000-000000000001',1000,'earn','Smoke seed','smoke:seed:user1','{}'::jsonb);
select trike_private.trike_apply_wallet_delta('00000000-0000-0000-0000-000000000002',500,'earn','Smoke seed','smoke:seed:user2','{}'::jsonb);
reset role;

insert into public.trike_prediction_markets(
  market_id,created_by,title,outcomes,status,close_at,rules_version
) values (
  '00000000-0000-0000-0000-000000000101',
  '00000000-0000-0000-0000-000000000001',
  'Smoke market: local verified race',
  array['PLAYER_A','PLAYER_B'],
  'open',
  now() + interval '2 seconds',
  1
);

set role service_role;
do $$
declare first_id uuid; second_id uuid;
begin
  first_id := public.trike_api_place_prediction(
    '00000000-0000-0000-0000-000000000101',
    '00000000-0000-0000-0000-000000000001',
    'PLAYER_A',100,'smoke-prediction-001'
  );
  second_id := public.trike_api_place_prediction(
    '00000000-0000-0000-0000-000000000101',
    '00000000-0000-0000-0000-000000000001',
    'PLAYER_A',100,'smoke-prediction-001'
  );
  if first_id <> second_id then raise exception 'prediction_idempotency_failed'; end if;
end $$;
reset role;

select pg_sleep(2.2);
insert into public.trike_race_results(race_id,track_id,ruleset_version,result_payload,server_verified,verified_at)
values (
  'trike-smoke-race-001','havana-smoke',1,
  jsonb_build_object('market_id','00000000-0000-0000-0000-000000000101','winning_outcome','PLAYER_A'),
  true,now()
);

set role service_role;
select public.trike_api_settle_prediction_market(
  '00000000-0000-0000-0000-000000000101','PLAYER_A','trike-smoke-race-001'
);
reset role;

do $$
declare actual_balance bigint;
begin
  select balance into actual_balance from public.trike_wallets where user_id='00000000-0000-0000-0000-000000000001';
  if actual_balance <> 995 then raise exception 'prediction_payout_or_stake_failed: %', actual_balance; end if;
end $$;

-- A resolved market and verified race evidence cannot be rewritten.
do $$
declare blocked boolean := false;
begin
  begin
    update public.trike_prediction_markets set title='tampered' where market_id='00000000-0000-0000-0000-000000000101';
  exception when others then blocked := true;
  end;
  if not blocked then raise exception 'resolved_market_was_mutable'; end if;
  blocked := false;
  begin
    update public.trike_race_results set result_payload='{}'::jsonb where race_id='trike-smoke-race-001';
  exception when others then blocked := true;
  end;
  if not blocked then raise exception 'verified_race_result_was_mutable'; end if;
end $$;

insert into public.trike_player_cards(user_id,card_id,quantity)
values('00000000-0000-0000-0000-000000000001','vehicle_bicitaxi_clasico',2);

set role service_role;
do $$
declare listing uuid; trade_one uuid; trade_two uuid;
begin
  listing := public.trike_api_create_card_listing(
    '00000000-0000-0000-0000-000000000001',
    'vehicle_bicitaxi_clasico',1,200,now()+interval '1 day'
  );
  trade_one := public.trike_api_buy_card_listing(
    '00000000-0000-0000-0000-000000000002',listing,1,'smoke-card-buy-001'
  );
  trade_two := public.trike_api_buy_card_listing(
    '00000000-0000-0000-0000-000000000002',listing,1,'smoke-card-buy-001'
  );
  if trade_one <> trade_two then raise exception 'trade_idempotency_failed'; end if;
end $$;
reset role;

do $$
declare buyer_balance bigint; seller_balance bigint; buyer_cards integer;
begin
  select balance into buyer_balance from public.trike_wallets where user_id='00000000-0000-0000-0000-000000000002';
  select balance into seller_balance from public.trike_wallets where user_id='00000000-0000-0000-0000-000000000001';
  select quantity into buyer_cards from public.trike_player_cards
    where user_id='00000000-0000-0000-0000-000000000002' and card_id='vehicle_bicitaxi_clasico';
  if buyer_balance <> 300 then raise exception 'buyer_wallet_atomicity_failed: %', buyer_balance; end if;
  if seller_balance <> 1185 then raise exception 'seller_wallet_atomicity_failed: %', seller_balance; end if;
  if buyer_cards <> 1 then raise exception 'card_transfer_atomicity_failed: %', buyer_cards; end if;
end $$;

-- Authenticated users can read only their own wallet and ledger rows.
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',false);
do $$
declare visible_rows integer;
begin
  select count(*) into visible_rows from public.trike_wallets;
  if visible_rows <> 1 then raise exception 'wallet_rls_isolation_failed: %', visible_rows; end if;
end $$;
reset role;

select 'TRIKE_ONLINE_SQL_SMOKE_OK: wallet idempotency, locked predictions, verified settlement, immutable results, atomic card trading, RLS' as result;
