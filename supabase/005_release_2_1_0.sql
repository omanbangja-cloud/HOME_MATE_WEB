-- Release marker only. Existing HomeMate and other shared data unchanged.
insert into public.hm_releases(version,notes)
values ('2.1.0','Official data gateway: K-apt list/base/detail, NEIS schools, Onbid property list, key status, school CSV; admin-only and data review')
on conflict (version) do nothing;
