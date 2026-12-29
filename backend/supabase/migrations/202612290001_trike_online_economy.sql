-- TRIKE online economy foundation. Apply only to a dedicated TRIKE Supabase project.
-- No existing project is modified by this repository commit.
create extension if not exists pgcrypto;

create table if not exists public.trike_player_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Piloto',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.trike_wallets (
  user_id uuid primary key references auth.users(id) on delete cascade,
  balance bigint not null default 0 check (balance >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.trike_wallet_ledger (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  idempotency_key text not null,
  kind text not null check (kind in ('earn','spend','stake','payout','refund','market_buy','market_sale','referral_reward')),
  delta bigint not null check (delta <> 0),
  balance_after bigint not null check (balance_after >= 0),
  reason text not null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique(user_id, idempotency_key)
);
create table if not exists public.trike_cards_catalog (
  card_id text primary key,
  name text not null,
  category text not null check (category in ('vehicle','component','collection','season')),
  rarity text not null check (rarity in ('common','uncommon','rare','epic','legendary','limited')),
  description text not null default '',
  artwork_path text,
  stats jsonb not null default '{}'::jsonb,
  competitive_modifier jsonb not null default '{}'::jsonb,
  enabled boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.trike_player_cards (
  user_id uuid not null references auth.users(id) on delete cascade,
  card_id text not null references public.trike_cards_catalog(card_id),
  quantity integer not null default 0 check (quantity >= 0),
  acquired_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key(user_id, card_id)
);
create table if not exists public.trike_prediction_markets (
  market_id uuid primary key default gen_random_uuid(),
  created_by uuid not null references auth.users(id),
  title text not null,
  outcomes text[] not null check (cardinality(outcomes) between 2 and 8),
  status text not null default 'open' check (status in ('open','closed','resolved','void')),
  close_at timestamptz not null,
  resolved_outcome text,
  resolution_ref text,
  rules_version integer not null default 1,
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  check (resolved_outcome is null or resolved_outcome = any(outcomes)),
  check ((status = 'resolved') = (resolved_outcome is not null))
);
create table if not exists public.trike_prediction_positions (
  position_id uuid primary key default gen_random_uuid(),
  market_id uuid not null references public.trike_prediction_markets(market_id),
  user_id uuid not null references auth.users(id),
  outcome text not null,
  stake bigint not null check (stake > 0),
  payout bigint not null default 0 check (payout >= 0),
  status text not null default 'locked' check (status in ('locked','won','lost','refunded')),
  idempotency_key text not null,
  created_at timestamptz not null default now(),
  settled_at timestamptz,
  unique(user_id, idempotency_key)
);
create table if not exists public.trike_card_listings (
  listing_id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references auth.users(id),
  card_id text not null references public.trike_cards_catalog(card_id),
  quantity integer not null check (quantity >= 0),
  unit_price bigint not null check (unit_price > 0),
  status text not null default 'active' check (status in ('active','sold','cancelled','expired')),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null
);
create table if not exists public.trike_card_trades (
  trade_id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.trike_card_listings(listing_id),
  buyer_id uuid not null references auth.users(id),
  seller_id uuid not null references auth.users(id),
  card_id text not null references public.trike_cards_catalog(card_id),
  quantity integer not null check (quantity > 0),
  total_price bigint not null check (total_price > 0),
  idempotency_key text not null unique,
  created_at timestamptz not null default now(),
  check (buyer_id <> seller_id)
);
create table if not exists public.trike_referrals (
  referral_id uuid primary key default gen_random_uuid(),
  inviter_id uuid not null references auth.users(id),
  referred_id uuid not null unique references auth.users(id),
  status text not null default 'pending' check (status in ('pending','qualified','rewarded','rejected')),
  qualified_at timestamptz,
  rewarded_at timestamptz,
  created_at timestamptz not null default now(),
  check (inviter_id <> referred_id)
);
create table if not exists public.trike_race_results (
  result_id uuid primary key default gen_random_uuid(),
  race_id text not null unique,
  track_id text not null,
  ruleset_version integer not null,
  result_payload jsonb not null,
  server_verified boolean not null default false,
  verified_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists trike_markets_open_close_idx on public.trike_prediction_markets(status, close_at);
create index if not exists trike_positions_market_idx on public.trike_prediction_positions(market_id, status);
create index if not exists trike_listings_search_idx on public.trike_card_listings(status, card_id, unit_price);
create index if not exists trike_ledger_user_created_idx on public.trike_wallet_ledger(user_id, created_at desc);

alter table public.trike_player_profiles enable row level security;
alter table public.trike_wallets enable row level security;
alter table public.trike_wallet_ledger enable row level security;
alter table public.trike_cards_catalog enable row level security;
alter table public.trike_player_cards enable row level security;
alter table public.trike_prediction_markets enable row level security;
alter table public.trike_prediction_positions enable row level security;
alter table public.trike_card_listings enable row level security;
alter table public.trike_card_trades enable row level security;
alter table public.trike_referrals enable row level security;
alter table public.trike_race_results enable row level security;

drop policy if exists trike_profile_read_own on public.trike_player_profiles;
create policy trike_profile_read_own on public.trike_player_profiles for select using (auth.uid() = user_id);
drop policy if exists trike_wallet_read_own on public.trike_wallets;
create policy trike_wallet_read_own on public.trike_wallets for select using (auth.uid() = user_id);
drop policy if exists trike_ledger_read_own on public.trike_wallet_ledger;
create policy trike_ledger_read_own on public.trike_wallet_ledger for select using (auth.uid() = user_id);
drop policy if exists trike_cards_catalog_read on public.trike_cards_catalog;
create policy trike_cards_catalog_read on public.trike_cards_catalog for select using (enabled = true);
drop policy if exists trike_player_cards_read_own on public.trike_player_cards;
create policy trike_player_cards_read_own on public.trike_player_cards for select using (auth.uid() = user_id);
drop policy if exists trike_markets_read_open on public.trike_prediction_markets;
create policy trike_markets_read_open on public.trike_prediction_markets for select using (status in ('open','closed','resolved','void'));
drop policy if exists trike_positions_read_own on public.trike_prediction_positions;
create policy trike_positions_read_own on public.trike_prediction_positions for select using (auth.uid() = user_id);
drop policy if exists trike_listings_read_active on public.trike_card_listings;
create policy trike_listings_read_active on public.trike_card_listings for select using (status = 'active' or auth.uid() = seller_id);
drop policy if exists trike_trades_read_party on public.trike_card_trades;
create policy trike_trades_read_party on public.trike_card_trades for select using (auth.uid() = buyer_id or auth.uid() = seller_id);
drop policy if exists trike_referrals_read_party on public.trike_referrals;
create policy trike_referrals_read_party on public.trike_referrals for select using (auth.uid() = inviter_id or auth.uid() = referred_id);
drop policy if exists trike_race_results_read_verified on public.trike_race_results;
create policy trike_race_results_read_verified on public.trike_race_results for select using (server_verified = true);

create schema if not exists trike_private;
revoke all on schema trike_private from public, anon, authenticated;
grant usage on schema trike_private to service_role;

create or replace function trike_private.trike_apply_wallet_delta(
  p_user_id uuid, p_delta bigint, p_kind text, p_reason text,
  p_idempotency_key text, p_metadata jsonb default '{}'::jsonb
) returns bigint
language plpgsql security definer set search_path = ''
as $$
declare current_balance bigint; next_balance bigint; existing_entry public.trike_wallet_ledger%rowtype;
begin
  if coalesce(current_setting('request.jwt.claim.role', true),'') <> 'service_role' then
    raise exception 'service_role_required';
  end if;
  if p_user_id is null or p_delta = 0 or p_delta < -1000000 or p_delta > 1000000
     or p_kind not in ('earn','spend','stake','payout','refund','market_buy','market_sale','referral_reward')
     or coalesce(trim(p_reason),'') = '' or coalesce(trim(p_idempotency_key),'') = '' then
    raise exception 'invalid_wallet_operation';
  end if;
  insert into public.trike_wallets(user_id, balance) values (p_user_id, 0) on conflict (user_id) do nothing;
  select balance into current_balance from public.trike_wallets where user_id = p_user_id for update;
  select * into existing_entry from public.trike_wallet_ledger where user_id=p_user_id and idempotency_key=p_idempotency_key;
  if found then
    if existing_entry.delta <> p_delta or existing_entry.kind <> p_kind then raise exception 'idempotency_conflict'; end if;
    return current_balance;
  end if;
  next_balance := current_balance + p_delta;
  if next_balance < 0 then raise exception 'insufficient_chavitos'; end if;
  update public.trike_wallets set balance=next_balance, updated_at=now() where user_id=p_user_id;
  insert into public.trike_wallet_ledger(user_id,idempotency_key,kind,delta,balance_after,reason,metadata)
  values (p_user_id,p_idempotency_key,p_kind,p_delta,next_balance,p_reason,coalesce(p_metadata,'{}'::jsonb));
  return next_balance;
end;
$$;
revoke all on function trike_private.trike_apply_wallet_delta(uuid,bigint,text,text,text,jsonb) from public, anon, authenticated;
grant execute on function trike_private.trike_apply_wallet_delta(uuid,bigint,text,text,text,jsonb) to service_role;
