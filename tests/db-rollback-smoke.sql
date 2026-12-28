-- Test only; requires privileged SQL access and at least two auth users. All synthetic records are rolled back.
do $test$
declare
  admin_id uuid;
  other_id uuid;
  fixture_id text := 'hm-transaction-test-' || gen_random_uuid()::text;
  fixture_rule text := fixture_id;
  n integer;
  p jsonb;
begin
  select id into admin_id from auth.users where email_confirmed_at is not null order by created_at limit 1;
  select id into other_id from auth.users where id<>admin_id and not exists(select 1 from public.hm_admin_users where user_id=id) limit 1;
  if admin_id is null or other_id is null then raise exception 'Test requires two existing accounts'; end if;
  begin
    insert into public.hm_admin_users(user_id) values(admin_id) on conflict do nothing;
    perform set_config('request.jwt.claim.sub',other_id::text,true);
    perform set_config('request.jwt.claims',jsonb_build_object('sub',other_id,'role','authenticated')::text,true);
    execute 'set local role authenticated';
    if auth.uid() is distinct from other_id then raise exception 'auth UID simulation failed'; end if;
    if public.hm_is_admin() or public.hm_take_trade_quota() then raise exception 'Non-admin RPC not denied'; end if;
    p:=jsonb_build_object('id',fixture_id,'name','Synthetic transaction test only','region','테스트구','price',7,'area',28,'units',1000,'type','급매','listingStatus','active','source','temporary rollback test','asOf',current_date::text);
    begin
      insert into public.hm_catalog(id,payload) values(fixture_id,p);
      raise exception 'Non-admin catalog write improperly allowed';
    exception when insufficient_privilege then null;
    end;
    insert into public.hm_alert_rules(owner_id,id,name,region,budget,area,units,types) values(other_id,fixture_rule,'Synthetic rule','테스트구',8,26,500,array['급매']);
    select count(*) into n from public.hm_alert_rules where id=fixture_rule;
    if n<>1 then raise exception 'Owner cannot access own rule'; end if;
    begin
      insert into public.hm_alert_rules(owner_id,id,name,budget,area,units,types) values(admin_id,fixture_rule,'Unauthorized',8,26,500,array['급매']);
      raise exception 'Cross-owner insert improperly allowed';
    exception when insufficient_privilege then null;
    end;
    execute 'reset role';
    perform set_config('request.jwt.claim.sub',admin_id::text,true);
    perform set_config('request.jwt.claims',jsonb_build_object('sub',admin_id,'role','authenticated')::text,true);
    execute 'set local role authenticated';
    if not public.hm_is_admin() then raise exception 'Admin RPC false'; end if;
    select count(*) into n from public.hm_alert_rules where id=fixture_rule;
    if n<>0 then raise exception 'Cross-owner select leaked rule'; end if;
    insert into public.hm_catalog(id,payload) values(fixture_id,p);
    update public.hm_catalog set payload=jsonb_set(payload,'{price}','6.5'::jsonb) where id=fixture_id;
    select count(*) into n from public.hm_alert_events where listing_id=fixture_id;
    if n<>0 then raise exception 'Cross-owner event leaked'; end if;
    execute 'reset role';
    perform set_config('request.jwt.claim.sub',other_id::text,true);
    perform set_config('request.jwt.claims',jsonb_build_object('sub',other_id,'role','authenticated')::text,true);
    execute 'set local role authenticated';
    select count(*) into n from public.hm_alert_events where listing_id=fixture_id and ((kind='new_match' and price=7) or (kind='price_drop' and price=6.5 and previous_price=7));
    if n<>2 then raise exception 'Expected two correct alert records, got %',n; end if;
    execute 'reset role';
    raise exception using errcode='Z0001', message='Test success: rollback all temporary records';
  exception when sqlstate 'Z0001' then null;
  end;
end;
$test$;
select 'PASS: admin authorization, rule ownership, private events, new-match and price-drop trigger; fixtures rolled back' as hm_test,
(select count(*) from public.hm_catalog where id like 'hm-transaction-test-%') as remaining_test_catalog,
(select count(*) from public.hm_alert_rules where id like 'hm-transaction-test-%') as remaining_test_rules,
(select count(*) from public.hm_alert_events where listing_id like 'hm-transaction-test-%') as remaining_test_events;
