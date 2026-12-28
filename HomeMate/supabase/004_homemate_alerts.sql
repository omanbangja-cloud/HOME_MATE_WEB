-- HomeMate-only server alert rules. Run after 001 and 003.
-- No push/email; events are created when approved catalog rows are inserted/updated.
begin;
create table if not exists public.hm_alert_rules (
 owner_id uuid not null references auth.users(id) on delete cascade,
 id text not null check(length(id) between 1 and 100),
 name text not null check(length(name) between 1 and 100),
 region text not null default '' check(length(region)<=100),
 budget numeric not null check(budget>0 and budget<=300),
 area numeric not null check(area>=0 and area<=150),
 units integer not null check(units>=0 and units<=50000),
 types text[] not null check(cardinality(types) between 1 and 4 and types <@ array['일반매매','급매','경매','공매']::text[]),
 active boolean not null default true,
 created_at timestamptz not null default now(),
 primary key(owner_id,id)
);
alter table public.hm_alert_rules enable row level security;
revoke all on public.hm_alert_rules from public,anon,authenticated;
grant select,insert,update,delete on public.hm_alert_rules to authenticated;
do $$ begin
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='hm_alert_rules' and policyname='hm_alert_rules_own') then
  create policy hm_alert_rules_own on public.hm_alert_rules for all to authenticated using ((select auth.uid())=owner_id) with check ((select auth.uid())=owner_id);
 end if;
end $$;
-- Cap server rules per user as well as in the browser.
create or replace function hm_private.hm_alert_rule_limit()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.owner_id::text,0));
 if not exists(select 1 from public.hm_alert_rules where owner_id=new.owner_id and id=new.id)
 and (select count(*) from public.hm_alert_rules where owner_id=new.owner_id)>=50 then
  raise exception 'HM_ALERT_RULE_LIMIT';
 end if;
 return new;
end;
$$;
revoke all on function hm_private.hm_alert_rule_limit() from public, anon, authenticated, service_role;
drop trigger if exists hm_alert_rule_limit_before_insert on public.hm_alert_rules;
create trigger hm_alert_rule_limit_before_insert before insert on public.hm_alert_rules
for each row execute function hm_private.hm_alert_rule_limit();
create table if not exists public.hm_alert_events (
 id bigint generated always as identity primary key,
 owner_id uuid not null references auth.users(id) on delete cascade,
 rule_id text not null,
 rule_name text not null,
 listing_id text not null,
 listing_name text not null,
 region text not null,
 kind text not null check(kind in ('new_match','price_drop')),
 price numeric not null,
 previous_price numeric,
 created_at timestamptz not null default now()
);
create index if not exists hm_alert_rules_active_budget on public.hm_alert_rules(budget) where active;
create index if not exists hm_alert_events_user_date on public.hm_alert_events(owner_id,created_at desc);
alter table public.hm_alert_events enable row level security;
revoke all on public.hm_alert_events from public,anon,authenticated;
grant select on public.hm_alert_events to authenticated;
revoke all on sequence public.hm_alert_events_id_seq from public, anon, authenticated;
do $$ begin
 if not exists(select 1 from pg_policies where schemaname='public' and tablename='hm_alert_events' and policyname='hm_alert_events_own_read') then
  create policy hm_alert_events_own_read on public.hm_alert_events for select to authenticated using ((select auth.uid())=owner_id);
 end if;
end $$;

create or replace function hm_private.hm_alert_matches(p jsonb, r public.hm_alert_rules)
returns boolean language plpgsql stable set search_path='' as $$
begin
 if p is null or jsonb_typeof(p->'price') is distinct from 'number' or jsonb_typeof(p->'area') is distinct from 'number' then return false; end if;
 if coalesce(p->>'listingStatus','unknown')='inactive' then return false; end if;
 if not coalesce((p->>'type')=any(r.types),false) then return false; end if;
 if (p->>'price')::numeric<=0 or (p->>'area')::numeric<=0 then return false; end if;
 if r.region<>'' and position(r.region in coalesce(p->>'region',''))=0 then return false; end if;
 if (p->>'price')::numeric>r.budget or (p->>'area')::numeric<r.area then return false; end if;
 if r.units>0 then
  if jsonb_typeof(p->'units') is distinct from 'number' then return false; end if;
  if (p->>'units')::numeric<r.units then return false; end if;
 end if;
 return true;
end;
$$;
revoke all on function hm_private.hm_alert_matches(jsonb,public.hm_alert_rules) from public, anon, authenticated, service_role;

create or replace function hm_private.hm_catalog_alert_trigger()
returns trigger language plpgsql security definer set search_path='' as $$
declare r public.hm_alert_rules;
        old_payload jsonb := null;
        old_price numeric := null;
        kind_text text;
begin
 if tg_op='UPDATE' then
  old_payload:=old.payload;
  if old_payload is not distinct from new.payload then return new; end if;
  if jsonb_typeof(old_payload->'price')='number' then old_price:=(old_payload->>'price')::numeric; end if;
 end if;
 if jsonb_typeof(new.payload->'price') is distinct from 'number' then return new; end if;
 for r in select * from public.hm_alert_rules where active and budget >= (new.payload->>'price')::numeric loop
  if not hm_private.hm_alert_matches(new.payload,r) then continue; end if;
  if not hm_private.hm_alert_matches(old_payload,r) then kind_text:='new_match';
  elsif old_price is not null and (new.payload->>'price')::numeric<old_price then kind_text:='price_drop';
  else continue;
  end if;
  insert into public.hm_alert_events(owner_id,rule_id,rule_name,listing_id,listing_name,region,kind,price,previous_price)
  values (r.owner_id,r.id,r.name,new.id,coalesce(new.payload->>'name',''),coalesce(new.payload->>'region',''),kind_text,(new.payload->>'price')::numeric,old_price);
 end loop;
 return new;
end;
$$;
revoke all on function hm_private.hm_catalog_alert_trigger() from public, anon, authenticated, service_role;
-- Recreate only the trigger owned by HomeMate, without modifying catalog data.
drop trigger if exists hm_catalog_alert_after_write on public.hm_catalog;
create trigger hm_catalog_alert_after_write after insert or update of payload on public.hm_catalog
for each row execute function hm_private.hm_catalog_alert_trigger();
commit;
