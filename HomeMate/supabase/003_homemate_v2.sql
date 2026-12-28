-- HomeMate 2.0 additive migration. Run after 001_homemate.sql.
-- This script changes only hm_* schema objects, not Shop-mate data.
begin;

create table if not exists public.hm_admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.hm_admin_users enable row level security;
revoke all on public.hm_admin_users from anon, authenticated;
grant select, insert, update, delete on public.hm_admin_users to service_role;
comment on table public.hm_admin_users is 'Explicit HomeMate administrators; assign by auth user ID in SQL editor. No automatic administrator assignment.';

create or replace function public.hm_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.hm_admin_users a where a.user_id = (select auth.uid()));
$$;
revoke all on function public.hm_is_admin() from public;
grant execute on function public.hm_is_admin() to authenticated;

create table if not exists public.hm_dataset (
  kind text not null check (kind in ('complexes','trades','schools')),
  id text not null,
  payload jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (kind,id),
  constraint hm_dataset_payload_valid check (
    length(id) between 1 and 120
    and jsonb_typeof(payload)='object'
    and payload ?& array['id','name','region','source','asOf']
    and payload->>'id'=id
    and length(payload->>'source')>0
    and octet_length(payload::text)<=12000
  )
);
alter table public.hm_dataset enable row level security;
revoke all on public.hm_dataset from anon, authenticated;
grant select on public.hm_dataset to anon, authenticated;
grant insert, update on public.hm_dataset to authenticated;
grant select, insert, update, delete on public.hm_dataset to service_role;
comment on table public.hm_dataset is 'Public-read, admin-write verified source data: complex metadata, reported transactions and schools. Never insert personal occupant data.';

do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_dataset' and policyname='hm_dataset_public_select') then
    create policy hm_dataset_public_select on public.hm_dataset for select to anon,authenticated using (true);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_dataset' and policyname='hm_dataset_admin_insert') then
    create policy hm_dataset_admin_insert on public.hm_dataset for insert to authenticated with check ((select public.hm_is_admin()));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_dataset' and policyname='hm_dataset_admin_update') then
    create policy hm_dataset_admin_update on public.hm_dataset for update to authenticated using ((select public.hm_is_admin())) with check ((select public.hm_is_admin()));
  end if;
end $$;

-- Existing catalog stays readable; authenticated administrators can upsert authorized data.
grant insert, update on public.hm_catalog to authenticated;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_catalog' and policyname='hm_catalog_admin_insert_v2') then
    create policy hm_catalog_admin_insert_v2 on public.hm_catalog for insert to authenticated with check ((select public.hm_is_admin()));
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='hm_catalog' and policyname='hm_catalog_admin_update_v2') then
    create policy hm_catalog_admin_update_v2 on public.hm_catalog for update to authenticated using ((select public.hm_is_admin())) with check ((select public.hm_is_admin()));
  end if;
end $$;

-- Admin-only public API rate guard. Count is per HomeMate administrator, per KST date.
create table if not exists public.hm_trade_api_quota (
 user_id uuid not null references auth.users(id) on delete cascade,
 quota_date date not null,
 calls integer not null default 0 check (calls between 0 and 20),
 primary key (user_id,quota_date)
);
alter table public.hm_trade_api_quota enable row level security;
revoke all on public.hm_trade_api_quota from anon,authenticated;
grant select, insert, update, delete on public.hm_trade_api_quota to service_role;

create or replace function public.hm_take_trade_quota()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare v_id uuid := auth.uid();
        v_date date := (now() at time zone 'Asia/Seoul')::date;
        v_count integer;
begin
  if v_id is null or not public.hm_is_admin() then return false; end if;
  insert into public.hm_trade_api_quota(user_id,quota_date,calls)
  values (v_id,v_date,1)
  on conflict (user_id,quota_date)
  do update set calls = public.hm_trade_api_quota.calls + 1
  where public.hm_trade_api_quota.calls < 20
  returning calls into v_count;
  return v_count is not null;
end;
$$;
revoke all on function public.hm_take_trade_quota() from public;
grant execute on function public.hm_take_trade_quota() to authenticated;

insert into public.hm_releases(version,notes)
values ('2.0.0','Separate complex, trade and school datasets; admin import, real-data endpoint, exploration, financing, auction checklist, local alerts')
on conflict (version) do nothing;
commit;

-- After reviewing selected account, explicitly insert its UUID in SQL editor:
-- select id, email from auth.users where email = 'YOUR_APPROVED_ADMIN_EMAIL';
-- insert into public.hm_admin_users(user_id) values ('YOUR_APPROVED_AUTH_USER_UUID') on conflict do nothing;
-- Do not grant a role to an unverified account. Re-run login to verify.
