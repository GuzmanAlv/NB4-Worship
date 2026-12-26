begin;
create table public.nb4_access (
 id uuid primary key references auth.users(id) on delete cascade,
 role text not null check (role in ('admin','member'))
);
create table public.nb4_content (
 id text primary key,
 data jsonb not null check (jsonb_typeof(data)='object' and data ? 'kind' and (data->>'kind') in ('event','member','notice','prayer','verse','faith','song') and (data->>'id')=id)
);
alter table public.nb4_access enable row level security;
alter table public.nb4_content enable row level security;
revoke all on public.nb4_access, public.nb4_content from public,anon,authenticated;
grant select on public.nb4_access to authenticated;
grant select,insert,update,delete on public.nb4_content to authenticated;
create policy own_role on public.nb4_access for select to authenticated using (id=(select auth.uid()));
create policy leader on public.nb4_content for all to authenticated
 using (exists(select 1 from public.nb4_access where role='admin' and id=(select auth.uid())))
 with check (exists(select 1 from public.nb4_access where role='admin' and id=(select auth.uid())));
create policy read_ministry on public.nb4_content for select to authenticated
 using (exists(select 1 from public.nb4_access where id=(select auth.uid())) and coalesce(data->>'status','') <> 'Borrador');
create policy personal_prayer on public.nb4_content for all to authenticated
 using (data->>'kind'='prayer' and data->>'owner'=(select auth.uid())::text and exists(select 1 from public.nb4_access where id=(select auth.uid())))
 with check (data->>'kind'='prayer' and data->>'owner'=(select auth.uid())::text and exists(select 1 from public.nb4_access where id=(select auth.uid())) and id ~ '^[0-9]{10,20}$' and jsonb_typeof(data->'title')='string' and jsonb_typeof(data->'body')='string' and data ?& array['id','title','body'] and data - array['id','kind','title','body','owner'] = '{}'::jsonb);
alter publication supabase_realtime add table public.nb4_content;
commit;
select relname,relrowsecurity from pg_class where oid in ('public.nb4_access'::regclass,'public.nb4_content'::regclass);
