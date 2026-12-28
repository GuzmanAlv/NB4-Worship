begin;
grant select on public.nb4_content to anon;
create policy published_nb4 on public.nb4_content for select to anon,authenticated using (
data->>'kind' in ('song','notice','verse','faith','event')
and coalesce(data->>'status','') in ('','Pendiente','Publicado','Realizado')
);
commit;
