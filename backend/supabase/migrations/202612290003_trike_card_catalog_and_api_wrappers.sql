-- Seed the original TRIKE card catalog and expose narrow server-only RPC wrappers.
insert into public.trike_cards_catalog(card_id,name,category,rarity,description,stats,competitive_modifier) values
('vehicle_bicitaxi_clasico','Bicitaxi clásico','vehicle','common','Triciclo tradicional de las calles cubanas. Carta de colección sin ventaja competitiva automática.','{"handling":72,"speed":58}'::jsonb,'{}'::jsonb),
('vehicle_mototriciclo_cubano','Mototriciclo cubano','vehicle','uncommon','Motor y estructura para recorridos urbanos. Carta de colección.','{"handling":68,"speed":76}'::jsonb,'{}'::jsonb),
('vehicle_electrico_solar','Triciclo eléctrico solar','vehicle','epic','Movilidad eléctrica con identidad cubana. Carta de colección.','{"handling":82,"speed":64}'::jsonb,'{}'::jsonb),
('vehicle_ecotaxi','Ecotaxi cubano','vehicle','uncommon','Vehículo para transportar pasajeros por la ciudad. Carta de colección.','{"handling":75,"speed":61}'::jsonb,'{}'::jsonb),
('part_rueda_16','Rueda urbana 16 pulgadas','component','common','Componente de colección; no concede ventaja automática.','{"durability":70}'::jsonb,'{}'::jsonb),
('part_motor_125','Motor 125 cc','component','common','Pieza histórica de colección.','{"durability":65}'::jsonb,'{}'::jsonb),
('cuba_habana','Serie La Habana','collection','epic','Colección inspirada en la capital cubana.','{}'::jsonb,'{}'::jsonb),
('season_isla_01','Isla en 3 ruedas · Temporada 1','season','limited','Primera serie de TRIKE.','{}'::jsonb,'{}'::jsonb)
on conflict(card_id) do nothing;

create or replace function trike_private.trike_cancel_card_listing(
  p_user_id uuid, p_listing_id uuid
) returns boolean
language plpgsql security definer set search_path = ''
as $$
declare l public.trike_card_listings%rowtype;
begin
  if coalesce(current_setting('request.jwt.claim.role', true),'') <> 'service_role' then raise exception 'service_role_required'; end if;
  select * into l from public.trike_card_listings where listing_id=p_listing_id for update;
  if not found or l.seller_id <> p_user_id or l.status <> 'active' then return false; end if;
  insert into public.trike_player_cards(user_id,card_id,quantity)
    values(l.seller_id,l.card_id,l.quantity)
    on conflict(user_id,card_id) do update set quantity=public.trike_player_cards.quantity + excluded.quantity,updated_at=now();
  update public.trike_card_listings set status='cancelled' where listing_id=p_listing_id;
  return true;
end;
$$;

-- PostgREST wrappers are SECURITY INVOKER (not DEFINER), and only service_role may execute them.
create or replace function public.trike_api_place_prediction(
  p_market_id uuid,p_user_id uuid,p_outcome text,p_stake bigint,p_idempotency_key text
) returns uuid language sql security invoker set search_path = ''
as $$ select trike_private.trike_place_prediction(p_market_id,p_user_id,p_outcome,p_stake,p_idempotency_key) $$;

create or replace function public.trike_api_create_card_listing(
  p_user_id uuid,p_card_id text,p_quantity integer,p_unit_price bigint,p_expires_at timestamptz
) returns uuid language sql security invoker set search_path = ''
as $$ select trike_private.trike_create_card_listing(p_user_id,p_card_id,p_quantity,p_unit_price,p_expires_at) $$;

create or replace function public.trike_api_buy_card_listing(
  p_buyer_id uuid,p_listing_id uuid,p_quantity integer,p_idempotency_key text
) returns uuid language sql security invoker set search_path = ''
as $$ select trike_private.trike_buy_card_listing(p_buyer_id,p_listing_id,p_quantity,p_idempotency_key) $$;

create or replace function public.trike_api_cancel_card_listing(
  p_user_id uuid,p_listing_id uuid
) returns boolean language sql security invoker set search_path = ''
as $$ select trike_private.trike_cancel_card_listing(p_user_id,p_listing_id) $$;

create or replace function public.trike_api_settle_prediction_market(
  p_market_id uuid,p_winning_outcome text,p_verified_race_id text
) returns jsonb language sql security invoker set search_path = ''
as $$ select trike_private.trike_settle_prediction_market(p_market_id,p_winning_outcome,p_verified_race_id) $$;

revoke all on function trike_private.trike_cancel_card_listing(uuid,uuid) from public, anon, authenticated;
grant execute on function trike_private.trike_cancel_card_listing(uuid,uuid) to service_role;
revoke all on function public.trike_api_place_prediction(uuid,uuid,text,bigint,text) from public, anon, authenticated;
revoke all on function public.trike_api_create_card_listing(uuid,text,integer,bigint,timestamptz) from public, anon, authenticated;
revoke all on function public.trike_api_buy_card_listing(uuid,uuid,integer,text) from public, anon, authenticated;
revoke all on function public.trike_api_cancel_card_listing(uuid,uuid) from public, anon, authenticated;
revoke all on function public.trike_api_settle_prediction_market(uuid,text,text) from public, anon, authenticated;
grant execute on function public.trike_api_place_prediction(uuid,uuid,text,bigint,text) to service_role;
grant execute on function public.trike_api_create_card_listing(uuid,text,integer,bigint,timestamptz) to service_role;
grant execute on function public.trike_api_buy_card_listing(uuid,uuid,integer,text) to service_role;
grant execute on function public.trike_api_cancel_card_listing(uuid,uuid) to service_role;
grant execute on function public.trike_api_settle_prediction_market(uuid,text,text) to service_role;
