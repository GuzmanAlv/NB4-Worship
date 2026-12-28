begin;
create extension if not exists pg_cron;
create extension if not exists pg_net;
create table if not exists public.nb4_push(id text primary key, payload jsonb not null, created_at timestamptz default now());
alter table public.nb4_push enable row level security;
revoke all on public.nb4_push from anon, authenticated, public;
grant select,insert,delete,update on public.nb4_push to service_role;
insert into public.nb4_push(id,payload) values('cron',jsonb_build_object('token',gen_random_uuid()::text)) on conflict do nothing;
select cron.schedule('nb4-alerts','*/5 * * * *',$cron$
 select net.http_post(url:='https://fwwjylcjtudozrenzcdw.supabase.co/functions/v1/nb4/send',headers:=jsonb_build_object('x-nb4-cron',(select payload->>'token' from public.nb4_push where id='cron')),body:='{}'::jsonb, timeout_milliseconds:=30000);
$cron$);
commit;
select jobname,active from cron.job where jobname='nb4-alerts';