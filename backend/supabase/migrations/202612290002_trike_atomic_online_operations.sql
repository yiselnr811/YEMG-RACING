-- Server-only, atomic online operations for TRIKE. Requires migration 001.
-- All functions live in the unexposed trike_private schema and use an empty search_path.
create or replace function trike_private.trike_place_prediction(
  p_market_id uuid, p_user_id uuid, p_outcome text, p_stake bigint, p_idempotency_key text
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare m public.trike_prediction_markets%rowtype; existing_position public.trike_prediction_positions%rowtype; existing_id uuid; new_id uuid;
begin
  if coalesce(current_setting('request.jwt.claim.role', true),'') <> 'service_role' then
    raise exception 'service_role_required';
  end if;
  if p_user_id is null or p_stake <= 0 or p_stake > 1000000 or coalesce(trim(p_idempotency_key),'') = '' then
    raise exception 'invalid_prediction';
  end if;
  select * into existing_position from public.trike_prediction_positions
    where user_id=p_user_id and idempotency_key=p_idempotency_key;
  if found then
    if existing_position.market_id <> p_market_id or existing_position.outcome <> p_outcome or existing_position.stake <> p_stake then
      raise exception 'idempotency_conflict';
    end if;
    return existing_position.position_id;
  end if;
  select * into m from public.trike_prediction_markets where market_id=p_market_id for update;
  if not found or m.status <> 'open' or m.close_at <= now() then raise exception 'market_closed'; end if;
  if not (p_outcome = any(m.outcomes)) then raise exception 'invalid_market_outcome'; end if;
  perform trike_private.trike_apply_wallet_delta(
    p_user_id, -p_stake, 'stake', 'Participación TRIKE PREDICT',
    'prediction-stake:' || p_idempotency_key, jsonb_build_object('market_id',p_market_id,'outcome',p_outcome)
  );
  insert into public.trike_prediction_positions(market_id,user_id,outcome,stake,idempotency_key)
    values (p_market_id,p_user_id,p_outcome,p_stake,p_idempotency_key)
    returning position_id into new_id;
  return new_id;
end;
$$;

create or replace function trike_private.trike_settle_prediction_market(
  p_market_id uuid, p_winning_outcome text, p_verified_race_id text
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  m public.trike_prediction_markets%rowtype;
  result_row public.trike_race_results%rowtype;
  total_pool bigint;
  winning_pool bigint;
  payout_pool bigint;
  v_payout bigint;
  pos record;
  settled_count integer := 0;
begin
  if coalesce(current_setting('request.jwt.claim.role', true),'') <> 'service_role' then
    raise exception 'service_role_required';
  end if;
  select * into m from public.trike_prediction_markets where market_id=p_market_id for update;
  if not found or m.status not in ('open','closed') or m.close_at > now() then
    raise exception 'market_not_settleable';
  end if;
  if not (p_winning_outcome = any(m.outcomes)) then raise exception 'invalid_market_outcome'; end if;
  select * into result_row from public.trike_race_results
    where race_id=p_verified_race_id and server_verified=true;
  if not found
     or result_row.result_payload->>'market_id' <> p_market_id::text
     or result_row.result_payload->>'winning_outcome' <> p_winning_outcome then
    raise exception 'verified_race_result_mismatch';
  end if;
  select coalesce(sum(stake),0) into total_pool
    from public.trike_prediction_positions where market_id=p_market_id and status='locked';
  select coalesce(sum(stake),0) into winning_pool
    from public.trike_prediction_positions where market_id=p_market_id and status='locked' and outcome=p_winning_outcome;
  if winning_pool = 0 then
    for pos in select * from public.trike_prediction_positions where market_id=p_market_id and status='locked' for update loop
      perform trike_private.trike_apply_wallet_delta(
        pos.user_id, pos.stake, 'refund', 'Devolución: mercado sin ganadores',
        'prediction-refund:' || pos.position_id::text, jsonb_build_object('market_id',p_market_id)
      );
      update public.trike_prediction_positions set status='refunded',payout=stake,settled_at=now()
        where position_id=pos.position_id;
      settled_count := settled_count + 1;
    end loop;
  else
    payout_pool := floor(total_pool::numeric * 0.95)::bigint;
    for pos in select * from public.trike_prediction_positions where market_id=p_market_id and status='locked' for update loop
      if pos.outcome = p_winning_outcome then
        v_payout := floor((payout_pool::numeric * pos.stake::numeric) / winning_pool::numeric)::bigint;
        if v_payout > 0 then
          perform trike_private.trike_apply_wallet_delta(
            pos.user_id, v_payout, 'payout', 'Premio TRIKE PREDICT',
            'prediction-payout:' || pos.position_id::text, jsonb_build_object('market_id',p_market_id,'race_id',p_verified_race_id)
          );
        end if;
        update public.trike_prediction_positions set status='won',payout=v_payout,settled_at=now()
          where position_id=pos.position_id;
      else
        update public.trike_prediction_positions set status='lost',payout=0,settled_at=now()
          where position_id=pos.position_id;
      end if;
      settled_count := settled_count + 1;
    end loop;
  end if;
  update public.trike_prediction_markets
    set status='resolved',resolved_outcome=p_winning_outcome,resolution_ref=p_verified_race_id,resolved_at=now()
    where market_id=p_market_id;
  return jsonb_build_object('market_id',p_market_id,'status','resolved','positions_settled',settled_count,'pool',total_pool);
end;
$$;

create or replace function trike_private.trike_create_card_listing(
  p_user_id uuid, p_card_id text, p_quantity integer, p_unit_price bigint, p_expires_at timestamptz
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare owned integer; new_listing uuid;
begin
  if coalesce(current_setting('request.jwt.claim.role', true),'') <> 'service_role' then raise exception 'service_role_required'; end if;
  if p_user_id is null or p_quantity <= 0 or p_unit_price <= 0 or p_expires_at <= now() or p_expires_at > now() + interval '30 days' then
    raise exception 'invalid_listing';
  end if;
  select quantity into owned from public.trike_player_cards
    where user_id=p_user_id and card_id=p_card_id for update;
  if not found or owned < p_quantity then raise exception 'insufficient_card_quantity'; end if;
  update public.trike_player_cards set quantity=quantity-p_quantity,updated_at=now()
    where user_id=p_user_id and card_id=p_card_id;
  insert into public.trike_card_listings(seller_id,card_id,quantity,unit_price,expires_at)
    values(p_user_id,p_card_id,p_quantity,p_unit_price,p_expires_at)
    returning listing_id into new_listing;
  return new_listing;
end;
$$;

create or replace function trike_private.trike_buy_card_listing(
  p_buyer_id uuid, p_listing_id uuid, p_quantity integer, p_idempotency_key text
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  l public.trike_card_listings%rowtype;
  total_cost bigint;
  seller_credit bigint;
  existing_trade_row public.trike_card_trades%rowtype;
  new_trade uuid;
begin
  if coalesce(current_setting('request.jwt.claim.role', true),'') <> 'service_role' then raise exception 'service_role_required'; end if;
  if p_buyer_id is null or p_quantity <= 0 or coalesce(trim(p_idempotency_key),'') = '' then raise exception 'invalid_purchase'; end if;
  select * into existing_trade_row from public.trike_card_trades where idempotency_key=p_idempotency_key;
  if found then
    if existing_trade_row.buyer_id <> p_buyer_id or existing_trade_row.card_id <> l.card_id or existing_trade_row.quantity <> p_quantity or existing_trade_row.total_price <> l.unit_price * p_quantity then raise exception 'idempotency_conflict'; end if;
    return existing_trade_row.trade_id;
  end if;
  select * into l from public.trike_card_listings where listing_id=p_listing_id for update;
  if not found or l.status <> 'active' or l.expires_at <= now() or l.quantity < p_quantity or l.seller_id=p_buyer_id then
    raise exception 'listing_unavailable';
  end if;
  total_cost := l.unit_price * p_quantity;
  seller_credit := floor(total_cost::numeric * 0.95)::bigint;
  perform trike_private.trike_apply_wallet_delta(
    p_buyer_id, -total_cost, 'market_buy', 'Compra de tarjeta TRIKE',
    'card-buy:' || p_idempotency_key, jsonb_build_object('listing_id',p_listing_id,'card_id',l.card_id)
  );
  perform trike_private.trike_apply_wallet_delta(
    l.seller_id, seller_credit, 'market_sale', 'Venta de tarjeta TRIKE',
    'card-sale:' || p_idempotency_key, jsonb_build_object('listing_id',p_listing_id,'card_id',l.card_id)
  );
  insert into public.trike_player_cards(user_id,card_id,quantity)
    values(p_buyer_id,l.card_id,p_quantity)
    on conflict(user_id,card_id) do update set quantity=public.trike_player_cards.quantity + excluded.quantity,updated_at=now();
  insert into public.trike_card_trades(buyer_id,seller_id,card_id,quantity,total_price,idempotency_key)
    values(p_buyer_id,l.seller_id,l.card_id,p_quantity,total_cost,p_idempotency_key)
    returning trade_id into new_trade;
  update public.trike_card_listings set quantity=quantity-p_quantity,
    status=case when quantity-p_quantity=0 then 'sold' else 'active' end
    where listing_id=p_listing_id;
  return new_trade;
end;
$$;

revoke all on function trike_private.trike_place_prediction(uuid,uuid,text,bigint,text) from public, anon, authenticated;
revoke all on function trike_private.trike_settle_prediction_market(uuid,text,text) from public, anon, authenticated;
revoke all on function trike_private.trike_create_card_listing(uuid,text,integer,bigint,timestamptz) from public, anon, authenticated;
revoke all on function trike_private.trike_buy_card_listing(uuid,uuid,integer,text) from public, anon, authenticated;
grant usage on schema trike_private to service_role;
grant execute on function trike_private.trike_place_prediction(uuid,uuid,text,bigint,text) to service_role;
grant execute on function trike_private.trike_settle_prediction_market(uuid,text,text) to service_role;
grant execute on function trike_private.trike_create_card_listing(uuid,text,integer,bigint,timestamptz) to service_role;
grant execute on function trike_private.trike_buy_card_listing(uuid,uuid,integer,text) to service_role;
