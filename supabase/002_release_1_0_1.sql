-- Optional release history; run after 001_homemate.sql.
insert into public.hm_releases(version, notes)
values ('1.0.1', 'Cloudflare Workers deployment configuration; UI and data retained')
on conflict (version) do nothing;
