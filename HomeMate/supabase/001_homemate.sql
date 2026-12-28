-- HomeMate v1.0.0. Run once in the SAME Supabase project used by SHOP MATE.
-- No operations on existing SHOP MATE tables, functions, policies or records.
-- PostgreSQL 15+ / Supabase.
begin;

create table if not exists public.hm_catalog (
  id text primary key,
  payload jsonb not null,
  updated_at timestamptz not null default now(),
  constraint hm_catalog_payload_check check (
    jsonb_typeof(payload) = 'object'
    and payload ?& array['id','name','region','price','area','type','source','asOf']
    and payload->>'id' = id
  )
);
comment on table public.hm_catalog is 'HomeMate source-attributed property catalog; never include private occupant or tenant details.';
alter table public.hm_catalog enable row level security;
revoke all on public.hm_catalog from anon, authenticated;
grant select on public.hm_catalog to anon, authenticated;
grant select, insert, update, delete on public.hm_catalog to service_role;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_catalog' and policyname='hm_catalog_public_read') then
    create policy hm_catalog_public_read on public.hm_catalog for select to anon, authenticated using (true);
  end if;
end $$;

create table if not exists public.hm_user_state (
  user_id uuid primary key references auth.users(id) on delete cascade,
  state jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  constraint hm_user_state_object check (jsonb_typeof(state)='object' and octet_length(state::text) <= 1048576)
);
comment on table public.hm_user_state is 'HomeMate private settings, saved filters, favorites and visit notes; isolated per auth user.';
alter table public.hm_user_state enable row level security;
revoke all on public.hm_user_state from anon, authenticated;
grant select, insert, update, delete on public.hm_user_state to authenticated;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_user_state' and policyname='hm_user_state_own_select') then
    create policy hm_user_state_own_select on public.hm_user_state for select to authenticated using ((select auth.uid())=user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_user_state' and policyname='hm_user_state_own_insert') then
    create policy hm_user_state_own_insert on public.hm_user_state for insert to authenticated with check ((select auth.uid())=user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_user_state' and policyname='hm_user_state_own_update') then
    create policy hm_user_state_own_update on public.hm_user_state for update to authenticated using ((select auth.uid())=user_id) with check ((select auth.uid())=user_id);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_user_state' and policyname='hm_user_state_own_delete') then
    create policy hm_user_state_own_delete on public.hm_user_state for delete to authenticated using ((select auth.uid())=user_id);
  end if;
end $$;

-- Read-only release record for future update/version checks. No forced update in v1.0.0.
create table if not exists public.hm_releases (
  version text primary key,
  released_at timestamptz not null default now(),
  notes text not null default ''
);
alter table public.hm_releases enable row level security;
revoke all on public.hm_releases from anon, authenticated;
grant select on public.hm_releases to anon, authenticated;
grant select, insert, update, delete on public.hm_releases to service_role;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_releases' and policyname='hm_releases_public_read') then
    create policy hm_releases_public_read on public.hm_releases for select to anon, authenticated using (true);
  end if;
end $$;
insert into public.hm_releases(version,notes) values ('1.0.0','PC web initial release: local demo, profile presets, comparisons, private state sync') on conflict (version) do nothing;
commit;

-- Catalog deliberately starts empty: no fictional records in production.
-- To import licensed/authorized data, insert validated payloads from an administrator
-- session / approved server-side ingestion job; never put service_role keys in web/.
