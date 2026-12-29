-- Immutable market terms after close and immutable verified race evidence.
create or replace function trike_private.trike_guard_prediction_market()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if old.status in ('resolved','void') or exists (
      select 1 from public.trike_prediction_positions p where p.market_id=old.market_id
    ) then
      raise exception 'market_with_positions_or_final_state_is_immutable';
    end if;
    return old;
  end if;

  if old.status in ('resolved','void') then
    raise exception 'final_market_is_immutable';
  end if;

  if (old.close_at <= now() or old.status <> 'open') and (
    new.title is distinct from old.title
    or new.outcomes is distinct from old.outcomes
    or new.close_at is distinct from old.close_at
    or new.created_by is distinct from old.created_by
    or new.rules_version is distinct from old.rules_version
  ) then
    raise exception 'market_terms_locked_after_close';
  end if;

  if new.status = 'resolved' and not exists (
    select 1 from public.trike_race_results r
    where r.race_id=new.resolution_ref
      and r.server_verified=true
      and r.result_payload->>'market_id'=new.market_id::text
      and r.result_payload->>'winning_outcome'=new.resolved_outcome
  ) then
    raise exception 'resolution_requires_matching_verified_race_result';
  end if;

  return new;
end;
$$;

drop trigger if exists trike_prediction_market_guard on public.trike_prediction_markets;
create trigger trike_prediction_market_guard
before update or delete on public.trike_prediction_markets
for each row execute function trike_private.trike_guard_prediction_market();

create or replace function trike_private.trike_guard_verified_race_result()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.server_verified = true then
    raise exception 'verified_race_result_is_immutable';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

drop trigger if exists trike_verified_race_result_guard on public.trike_race_results;
create trigger trike_verified_race_result_guard
before update or delete on public.trike_race_results
for each row execute function trike_private.trike_guard_verified_race_result();

revoke all on function trike_private.trike_guard_prediction_market() from public, anon, authenticated;
revoke all on function trike_private.trike_guard_verified_race_result() from public, anon, authenticated;
